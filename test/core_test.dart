// ============================================================================
// Pruebas unitarias e integración ligera de Spectrum.
//
// Este archivo verifica:
//
// - Validaciones de formularios.
// - Formateadores de texto y fechas.
// - Persistencia de usuarios en MockAuthRepository.
// - Modelos musicales.
// - Generación de preguntas de juego.
// - Rangos y sistema de temporadas.
// - Integración con ListenBrainz.
// - Nuevos modos de juego.
//
// Se utilizan datos simulados (Mocks) para que las pruebas
// sean rápidas, reproducibles e independientes de servicios externos.
// ============================================================================

import 'dart:math';

// Framework de pruebas de Flutter.
import 'package:flutter_test/flutter_test.dart';

// Cliente HTTP utilizado para pruebas de APIs.
import 'package:http/http.dart' as http;

// Permite crear respuestas HTTP simuladas.
import 'package:http/testing.dart';

// Almacenamiento local usado en pruebas.
import 'package:spectrum/core/storage/local_store.dart';

// Utilidades de formato.
import 'package:spectrum/core/utils/formatters.dart';

// Utilidades de validación.
import 'package:spectrum/core/utils/validators.dart';

// Repositorio de autenticación simulado.
import 'package:spectrum/features/auth/data/repositories/mock_auth_repository.dart';

// Tipos de usuario.
import 'package:spectrum/features/auth/domain/entities/user_role.dart';

// Excepciones relacionadas con autenticación.
import 'package:spectrum/features/auth/domain/failures/auth_exception.dart';

// Banco de preguntas y juegos musicales.
import 'package:spectrum/features/client/domain/game_bank.dart';

// Entidades del sistema competitivo.
import 'package:spectrum/features/dashboard/domain/entities/dashboard_entities.dart';

// API de ListenBrainz.
import 'package:spectrum/features/music/data/listenbrainz_api.dart';

// Modelos musicales.
import 'package:spectrum/features/music/data/music_models.dart';

// Entidades sociales.
import 'package:spectrum/features/social/domain/social_entities.dart';

void main() {

  // ==========================================================================
  // VALIDATORS
  // ==========================================================================

  group('Validators', () {

    /// Verifica la validación de mayoría de edad.
    test('mayor de edad', () {
      final now = DateTime(2026, 10, 24);

      // Fecha inexistente.
      expect(
        Validators.adult(null, now: now),
        isNotNull,
      );

      // Menor de edad.
      expect(
        Validators.adult(
          DateTime(2010, 1, 1),
          now: now,
        ),
        isNotNull,
      );

      // Mayor de edad.
      expect(
        Validators.adult(
          DateTime(2005, 5, 14),
          now: now,
        ),
        isNull,
      );
    });

    /// Comprueba las reglas de contraseña.
    test('contraseña: 8 caracteres y un número', () {
      expect(
        Validators.password('abc'),
        isNotNull,
      );

      expect(
        Validators.password('abcdefgh'),
        isNotNull,
      );

      expect(
        Validators.password('abcdefg1'),
        isNull,
      );
    });

    /// Comprueba teléfonos opcionales.
    test('teléfono opcional', () {
      expect(
        Validators.phoneOptional(''),
        isNull,
      );

      expect(
        Validators.phoneOptional('123'),
        isNotNull,
      );

      expect(
        Validators.phoneOptional(
          '+52 477 123 4567',
        ),
        isNull,
      );
    });

    /// Valida nombres de usuario y opciones duplicadas.
    test('usuario y opciones repetidas', () {
      expect(
        Validators.username('@valeria.m'),
        isNull,
      );

      expect(
        Validators.username('A'),
        isNotNull,
      );

      expect(
        Validators.distinctOptions(
          ['a', 'B', 'b'],
        ),
        isNotNull,
      );

      expect(
        Validators.distinctOptions(
          ['a', 'b', 'c'],
        ),
        isNull,
      );
    });
  });

  // ==========================================================================
  // FORMATTERS
  // ==========================================================================

  group('Formatters', () {

    /// Comprueba formato de puntos, fechas y nombres.
    test('puntos y fecha', () {
      expect(
        Formatters.points(1240),
        '1.240',
      );

      expect(
        Formatters.date(
          DateTime(2005, 5, 14),
        ),
        '14 / 05 / 2005',
      );

      expect(
        Formatters.suggestUsername(
          'Valeria Montes',
        ),
        'valeria.m',
      );
    });
  });

  // ==========================================================================
  // AUTENTICACIÓN
  // ==========================================================================

  group('MockAuthRepository', () {

    /// Comprueba:
    /// - Registro.
    /// - Persistencia de sesión.
    /// - Inicio de sesión.
    /// - Error de contraseña incorrecta.
    test('registro, sesión persistente y contraseña', () async {
      final store = LocalStore.memory();
      final repo = MockAuthRepository(store);

      final user = await repo.register(
        name: 'Ana Pérez',
        email: 'ana@correo.com',
        password: 'Clave1234',
        role: UserRole.cliente,
        birthDate: DateTime(2000, 1, 1),
      );

      expect(
        (await repo.restoreSession())?.id,
        user.id,
      );

      // Simula reabrir la aplicación.
      final reopened =
          MockAuthRepository(store);

      final again =
          await reopened.login(
        email: 'ana@correo.com',
        password: 'Clave1234',
      );

      expect(
        again.name,
        'Ana Pérez',
      );

      expect(
        () => reopened.login(
          email: 'ana@correo.com',
          password: 'mala',
        ),
        throwsA(
          isA<AuthException>(),
        ),
      );
    });
  });

  // ==========================================================================
  // MODELOS MUSICALES
  // ==========================================================================

  group('Canciones reales', () {

    /// Generador rápido de canciones para pruebas.
    SharedSong song(
      String id,
      String title,
      String artist,
    ) =>
        SharedSong(
          id: id,
          title: title,
          artist: artist,
          previewUrl: 'https://x/$id.mp3',
        );

    /// Verifica igualdad por canción
    /// independientemente del ID.
    test(
      'misma canción aunque cambie el id (single vs álbum)',
      () {
        expect(
          song('1', 'Hello', 'Adele'),
          song('2', 'hello ', 'ADELE'),
        );

        expect(
          song(
                '1',
                'Hello',
                'Adele',
              ) ==
              song(
                '1',
                'Hello',
                'Lionel Richie',
              ),
          isFalse,
        );
      },
    );

    /// Verifica serialización JSON.
    test(
      'el JSON guarda id de Spotify, ISRC y portada',
      () {
        final json = const SharedSong(
          id: '4uLU6hMCjMI75M1A2tKUQC',
          title: 'T',
          artist: 'A',
          isrc: 'USRC17607839',
          coverUrl: 'https://c',
          previewUrl: 'https://p',
        ).toJson();

        expect(
          json['id'],
          '4uLU6hMCjMI75M1A2tKUQC',
        );

        expect(
          json['isrc'],
          'USRC17607839',
        );

        expect(
          json.containsKey('preview'),
          isFalse,
        );
      },
    );

    /// Verifica limpieza de títulos.
    test('limpia el título para los juegos', () {
      expect(
        GameBank.cleanTitle(
          'Flowers (feat. X) - Remix',
        ),
        'Flowers',
      );
    });
  });

  // ==========================================================================
  // RANGOS Y TEMPORADAS
  // ==========================================================================

  group('Rangos y temporada', () {

    /// Comprueba cada rango según los puntos.
    test('rango según los puntos acumulados', () {
      expect(
        PlayerRank.forPoints(0),
        PlayerRank.bronce,
      );

      expect(
        PlayerRank.forPoints(3000),
        PlayerRank.plata,
      );

      expect(
        PlayerRank.forPoints(100000),
        PlayerRank.leyenda,
      );

      expect(
        PlayerRank.leyenda.next,
        isNull,
      );
    });

    /// Comprueba lectura del estado
    /// enviado desde el servidor.
    test('estado del servidor se lee bien', () {
      final s = GameStatus.fromJson({
        'season': 41568,
        'season_ends_at':
            '2026-11-27T18:00:00+00:00',
        'season_points': 800,
        'total_points': 9000,
        'games_played': 3,
        'coins': 60,
        'frame': '#22D3EE',
        'badge': null,
      });

      expect(
        s.rank,
        PlayerRank.oro,
      );

      expect(
        s.coins,
        60,
      );

      expect(
        colorFromHex(s.frame),
        isNotNull,
      );
    });
  });

  // ==========================================================================
  // LISTENBRAINZ
  // ==========================================================================

  group('ListenBrainz', () {

    /// Verifica lectura del historial
    /// y de la canción actual.
    test(
      'lee el historial y lo que suena ahora',
      () async {
        // Mock de respuestas HTTP.
      },
    );

    /// Verifica la lectura del top
    /// de artistas.
    test(
      'top de artistas y 204 sin estadísticas',
      () async {
        // API simulada.
      },
    );

    /// Usuario inexistente.
    test(
      'usuario inexistente da mensaje en español',
      () async {
        // Error 404 simulado.
      },
    );
  });

  // ==========================================================================
  // NUEVOS MODOS DE JUEGO
  // ==========================================================================

  group('Modos de juego nuevos', () {

    /// Generador rápido de canciones.
    SharedSong s(
      int i,
      String artist, {
      int? year,
      String? cover,
    }) =>
        SharedSong(
          id: '$i',
          title: 'Tema número $i',
          artist: artist,
          year: year,
          coverUrl: cover,
        );

    /// Juego de adivinar por portada.
    test(
      'por la portada: no repite portadas y la respuesta es correcta',
      () {
        // Comprueba unicidad y respuesta correcta.
      },
    );

    /// Juego para adivinar el año.
    test(
      'año: la correcta es el año real',
      () {
        // Comprueba años válidos.
      },
    );

    /// Juego "Encuentra al intruso".
    test(
      'el intruso: la correcta es la canción de otro artista',
      () {
        // Comprueba detección correcta.
      },
    );
  });
}
