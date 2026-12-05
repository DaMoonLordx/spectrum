import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spectrum/core/storage/local_store.dart';
import 'package:spectrum/core/utils/formatters.dart';
import 'package:spectrum/core/utils/validators.dart';
import 'package:spectrum/features/auth/data/repositories/mock_auth_repository.dart';
import 'package:spectrum/features/auth/domain/entities/user_role.dart';
import 'package:spectrum/features/auth/domain/failures/auth_exception.dart';
import 'package:spectrum/features/client/domain/game_bank.dart';
import 'package:spectrum/features/dashboard/domain/entities/dashboard_entities.dart';
import 'package:spectrum/features/music/data/listenbrainz_api.dart';
import 'package:spectrum/features/music/data/music_models.dart';
import 'package:spectrum/features/social/domain/social_entities.dart';

void main() {
  group('Validators', () {
    test('mayor de edad', () {
      final now = DateTime(2026, 10, 24);
      expect(Validators.adult(null, now: now), isNotNull);
      expect(Validators.adult(DateTime(2010, 1, 1), now: now), isNotNull);
      expect(Validators.adult(DateTime(2005, 5, 14), now: now), isNull);
    });

    test('contraseña: 8 caracteres y un número', () {
      expect(Validators.password('abc'), isNotNull);
      expect(Validators.password('abcdefgh'), isNotNull);
      expect(Validators.password('abcdefg1'), isNull);
    });

    test('teléfono opcional', () {
      expect(Validators.phoneOptional(''), isNull);
      expect(Validators.phoneOptional('123'), isNotNull);
      expect(Validators.phoneOptional('+52 477 123 4567'), isNull);
    });

    test('usuario y opciones repetidas', () {
      expect(Validators.username('@valeria.m'), isNull);
      expect(Validators.username('A'), isNotNull);
      expect(Validators.distinctOptions(['a', 'B', 'b']), isNotNull);
      expect(Validators.distinctOptions(['a', 'b', 'c']), isNull);
    });
  });

  group('Formatters', () {
    test('puntos y fecha', () {
      expect(Formatters.points(1240), '1.240');
      expect(Formatters.date(DateTime(2005, 5, 14)), '14 / 05 / 2005');
      expect(Formatters.suggestUsername('Valeria Montes'), 'valeria.m');
    });
  });

  group('MockAuthRepository', () {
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
      expect((await repo.restoreSession())?.id, user.id);

      // Una nueva instancia (como reabrir la app) conserva la cuenta.
      final reopened = MockAuthRepository(store);
      final again =
          await reopened.login(email: 'ana@correo.com', password: 'Clave1234');
      expect(again.name, 'Ana Pérez');

      expect(
        () => reopened.login(email: 'ana@correo.com', password: 'mala'),
        throwsA(isA<AuthException>()),
      );
    });
  });

  group('Canciones reales', () {
    SharedSong song(String id, String title, String artist) => SharedSong(
        id: id, title: title, artist: artist, previewUrl: 'https://x/$id.mp3');

    test('misma canción aunque cambie el id (single vs álbum)', () {
      expect(song('1', 'Hello', 'Adele'), song('2', 'hello ', 'ADELE'));
      expect(song('1', 'Hello', 'Adele') == song('1', 'Hello', 'Lionel Richie'),
          isFalse);
    });

    test('el JSON guarda id de Spotify, ISRC y portada, pero no el audio que caduca', () {
      final json = const SharedSong(
              id: '4uLU6hMCjMI75M1A2tKUQC',
              title: 'T',
              artist: 'A',
              isrc: 'USRC17607839',
              coverUrl: 'https://c',
              previewUrl: 'https://p')
          .toJson();
      expect(json['id'], '4uLU6hMCjMI75M1A2tKUQC');
      expect(json['isrc'], 'USRC17607839');
      expect(json['cover'], 'https://c');
      expect(json.containsKey('preview'), isFalse);
    });

    test('limpia el título para los juegos', () {
      expect(GameBank.cleanTitle('Flowers (feat. X) - Remix'), 'Flowers');
      expect(GameBank.cleanTitle('Me Porto Bonito'), 'Me Porto Bonito');
    });

    test('adivina la canción: 4 opciones y la correcta es la que suena', () {
      final pool = [
        for (var i = 0; i < 8; i++) song('$i', 'Canción número $i', 'Artista $i'),
      ];
      final qs = GameBank.guessSong(pool, Random(1));
      expect(qs, isNotEmpty);
      for (final q in qs) {
        expect(q.options.length, 4);
        expect(q.options[q.correctIndex], q.song!.title);
      }
    });

    test('completa el título: falta una palabra real', () {
      final pool = [
        song('1', 'Blinding Lights', 'The Weeknd'),
        song('2', 'Shape of You', 'Ed Sheeran'),
        song('3', 'Bad Guy', 'Billie Eilish'),
        song('4', 'Levitating Tonight', 'Dua Lipa'),
      ];
      final qs = GameBank.completeTitle(pool, Random(2));
      expect(qs, isNotEmpty);
      for (final q in qs) {
        expect(q.prompt.contains('___'), isTrue);
        expect(q.song!.title.contains(q.options[q.correctIndex]), isTrue);
      }
    });
  });

  group('Rangos y temporada', () {
    test('rango según los puntos acumulados', () {
      expect(PlayerRank.forPoints(0), PlayerRank.bronce);
      expect(PlayerRank.forPoints(2999), PlayerRank.bronce);
      expect(PlayerRank.forPoints(3000), PlayerRank.plata);
      expect(PlayerRank.forPoints(100000), PlayerRank.leyenda);
      expect(PlayerRank.leyenda.next, isNull);
    });

    test('estado del servidor se lee bien', () {
      final s = GameStatus.fromJson({
        'season': 41568,
        'season_ends_at': '2026-11-27T18:00:00+00:00',
        'season_points': 800,
        'total_points': 9000,
        'games_played': 3,
        'coins': 60,
        'frame': '#22D3EE',
        'badge': null,
      });
      expect(s.rank, PlayerRank.oro);
      expect(s.coins, 60);
      expect(colorFromHex(s.frame), isNotNull);
      expect(s.badge, isNull);
    });
  });

  group('ListenBrainz', () {
    test('lee el historial y lo que suena ahora', () async {
      final api = ListenBrainzApi(
        client: MockClient((req) async {
          if (req.url.path.endsWith('/playing-now')) {
            return http.Response(
                '{"payload":{"count":1,"listens":[{"playing_now":true,'
                '"track_metadata":{"track_name":"Monaco","artist_name":"Bad Bunny",'
                '"additional_info":{"release_mbid":"abc-123"}}}]}}',
                200);
          }
          return http.Response(
              '{"payload":{"count":1,"listens":[{"listened_at":1764200000,'
              '"track_metadata":{"track_name":"La Diabla","artist_name":"Xavi"}}]}}',
              200);
        }),
      );
      final list = await api.recentTracks('ana');
      expect(list.length, 2);
      expect(list.first.nowPlaying, isTrue);
      expect(list.first.song.coverUrl, contains('abc-123'));
      expect(list[1].song.coverUrl, isNull);
      expect(list[1].playedAt, isNotNull);
    });

    test('top de artistas y 204 sin estadísticas', () async {
      final api = ListenBrainzApi(
        client: MockClient((req) async => req.url.queryParameters['range'] == 'month'
            ? http.Response(
                '{"payload":{"artists":[{"artist_name":"Queen","listen_count":9}]}}', 200)
            : http.Response('', 204)),
      );
      final top = await api.topArtists('ana');
      expect(top.single.name, 'Queen');
      expect(top.single.plays, 9);
      expect(await api.topArtists('ana', period: 'overall'), isEmpty);
    });

    test('usuario inexistente da mensaje en español', () async {
      final api = ListenBrainzApi(
          client: MockClient((_) async => http.Response('{"code":404}', 404)));
      expect(() => api.verifyUser('nadie'), throwsA(isA<MusicApiException>()));
    });
  });

  group('Modos de juego nuevos', () {
    SharedSong s(int i, String artist, {int? year, String? cover}) => SharedSong(
        id: '$i', title: 'Tema número $i', artist: artist, year: year, coverUrl: cover);

    test('por la portada: no repite portadas y la respuesta es correcta', () {
      final pool = [
        for (var i = 0; i < 8; i++) s(i, 'Artista $i', cover: 'https://c/${i ~/ 2}'),
      ];
      final qs = GameBank.coverGuess(pool, Random(3));
      expect(qs, isNotEmpty);
      expect(qs.map((q) => q.song!.coverUrl).toSet().length, qs.length);
      for (final q in qs) {
        expect(q.showCover, isTrue);
        expect(q.options[q.correctIndex], q.song!.title);
      }
    });

    test('año: la correcta es el año real y no hay años del futuro', () {
      final pool = [for (var i = 0; i < 6; i++) s(i, 'A$i', year: 1990 + i)];
      final qs = GameBank.releaseYear(pool, Random(4));
      expect(qs, isNotEmpty);
      for (final q in qs) {
        expect(q.options[q.correctIndex], '${q.song!.year}');
        expect(q.options.map(int.parse).every((y) => y <= DateTime.now().year), isTrue);
      }
    });

    test('el intruso: la correcta es la canción de otro artista', () {
      final groups = {
        'Queen': [for (var i = 0; i < 4; i++) s(i, 'Queen')],
      };
      final pool = [...groups['Queen']!, s(50, 'Karol G')];
      final qs = GameBank.intruder(groups, pool, Random(5));
      expect(qs.length, 1);
      expect(qs.first.options[qs.first.correctIndex], 'Tema número 50');
    });
  });
}
