# Spectrum

App Flutter para conectar personas por gustos musicales. Tres roles
(Administrador, Cliente, Operador), cada uno con sus pantallas y su formulario
que **guarda datos** en el dispositivo.

## Cómo correrla

```bash
flutter pub get
flutter run --dart-define-from-file=claves.json   # ver SPOTIFY.md y LISTENBRAINZ.md
```

Necesita internet: la música es **real** y viene de la **API oficial de
Spotify**. Primero sigue `SPOTIFY.md` (crear la app con tu cuenta Premium y
poner las claves en `claves.json`). Si algo falla al compilar después de
cambiar dependencias: `flutter clean && flutter pub get`.

## Música real (Spotify)

Todas las canciones y artistas vienen de Spotify. No hay catálogo inventado.
Las personas que usan la app **no** inician sesión en Spotify ni necesitan
Premium.

| Dónde | Qué hace |
|---|---|
| Perfil musical / Preferencias | Géneros de Spotify, buscar artistas y canciones reales (hasta 6) |
| Explorar | Buscar en Spotify, populares, "Para ti" (populares de tus géneros), por género; ▶ escucha 30 s, ♥ añade a favoritas, ↗ abre en Spotify |
| Chat | Botón ♪: busca una canción de Spotify y la envías; quien la recibe la escucha o la abre en Spotify |
| Inicio / Detalle | La compatibilidad compara tus géneros, artistas y canciones reales con los de la otra persona (en Supabase) |
| Juegos | *Adivina la canción* suena la muestra real; *Completa el título* usa títulos reales; *Trivia* mezcla "¿Quién canta…?" + preguntas generales + las del admin |

**Audio de 30 s:** Spotify ya no lo da a apps nuevas, así que se busca la
misma grabación en Deezer con su código ISRC (gratis, sin clave).

Código: `lib/features/music/` (`spotify_api.dart`, `deezer_audio.dart`,
`preview_player.dart`, `music_search_sheet.dart`).

**Limitación:** corre la app en **Android o Windows**; en Chrome no funciona
(Spotify y Deezer no permiten esas llamadas desde el navegador).

## La app de música de cada persona (ListenBrainz)

Cada usuario conecta **su** cuenta de ListenBrainz (gratis), que recibe lo que
escucha en Spotify, YouTube Music, Apple Music, Deezer… Así Spectrum compara
lo que **realmente escucha** cada quien, sin el límite de 5 usuarios de
Spotify. Ver `LISTENBRAINZ.md`.

- Perfil → **🎧 Tu app de música**: conectar, sincronizar, ver lo escuchado
  recientemente y llenar el perfil con lo que más escuchas.
- La compatibilidad y las Coincidencias usan ese historial.

## Amigos, puntos y recompensas

| Dónde | Qué hace |
|---|---|
| Pestaña **Amigos** | Busca personas por @usuario o nombre, envía/acepta solicitudes, ve a tus amigos con su rango y puntos |
| **Rangos** | Por puntos acumulados en todas las partidas: 🥉 Bronce (0) · 🥈 Plata (3,000) · 🥇 Oro (8,000) · 💠 Platino (15,000) · 💎 Diamante (30,000) · 🌟 Leyenda (60,000) |
| **Temporadas de 12 h** | De 00:00 a 12:00 y de 12:00 a 24:00 (hora de México). Cada partida suma a la temporada; al cerrar, entre tus amigos: 🥇 100 monedas · 🥈 60 · 🥉 30 · por jugar 10 |
| **Ranking** | Temporada actual con cuenta regresiva, entre Amigos o entre Conexiones. En Chats aparece quién va primero entre tus conexiones |
| **Tienda** | Canjea monedas por marcos de foto e insignias que ven los demás en el ranking |
| **Coincidencias** | Canciones que tú y tus amigos escucharon con ▶ (últimos 30 días) o tienen de favoritas, y artistas en común |

Las reglas (puntos, premios, monedas) se calculan en el servidor
(`supabase/juegos_amigos.sql`), así nadie puede darse puntos de más desde la app.

## Notificaciones

- **Campanita** (Inicio, Juegos, Amigos): mensajes, solicitudes de amistad,
  amistades aceptadas, conexiones nuevas, "me gusta" y cuando un amigo te
  supera en el ranking. Llegan al instante con Supabase Realtime.
- **Notificación del celular** para lo mismo, según lo que elijas en
  Ajustes → Notificaciones (respeta "No molestar").
- **Recordatorio de racha** a las 7:00 p. m. si ese día no has jugado.

Nota: las notificaciones de mensajes, amigos y ranking llegan mientras la app
está abierta o en segundo plano. Para recibirlas con la app totalmente
cerrada haría falta Firebase Cloud Messaging (push). El recordatorio de racha
sí llega con la app cerrada (está programado en el celular).

## Modos de juego (10)

Trivia · Adivina la canción · Completa el título · ¿Quién canta? ·
Adivina el artista · Por la portada · ¿En qué año salió? · El intruso ·
Ronda relámpago (6 s, puntos dobles) · Mezcla. Además hay un **modo del día**.
Cada partida mezcla populares de ahora, de tus géneros y de una década al
azar, así que casi nunca se repite.

## Servidor real (Supabase)

Ver `SUPABASE.md` para crear el proyecto y correr con tus claves.
Sin claves, la app funciona en modo local: puedes armar tu perfil con
canciones reales, explorar y jugar, pero **no aparecen personas** (ya no se
inventan perfiles). Para conocer personas y comparar canciones hace falta
Supabase con al menos dos cuentas cliente.

## Cuentas de prueba (solo modo demostración)

| Rol | Correo | Contraseña |
|---|---|---|
| Administrador | admin@spectrum.com | Admin1234 |
| Cliente | cliente@spectrum.com | Cliente1234 |
| Operador | operador@spectrum.com | Operador1234 |

También puedes registrar cuentas nuevas (mayores de 18 años). Todo cliente
(incluida la cuenta de prueba) pasa por "Paso 2 de 3: crea tu perfil musical",
donde elige géneros, artistas y canciones reales.

## Pantallas (según los mockups)

- Splash → Bienvenida → Crear cuenta / Iniciar sesión
- Cliente: Inicio (Pasar / Me gusta), Explorar, Juegos (+ partida con
  temporizador y resultados), Chats (+ conversación), Perfil
- Ajustes: Editar perfil, Propiedades de la cuenta, Apariencia,
  Notificaciones, Preferencias musicales, Privacidad, Usuarios bloqueados
- Diálogo "¿Cerrar sesión?"
- Admin: usuarios, trivias, nueva trivia · Operador: reportes, historial,
  revisar reporte

## Formularios por rol (guardan datos)

| Rol | Formulario | Qué se guarda |
|---|---|---|
| Admin | Nueva pregunta de trivia | Banco de trivias (aparece en el juego del cliente) |
| Cliente | Perfil musical / Editar perfil / Preferencias musicales | Perfil, géneros, artistas y canciones reales, dificultad |
| Operador | Revisar reporte | Resolución en el historial |

## Persistencia

`shared_preferences` guarda (por cuenta): sesión, perfil, ajustes, conexiones,
chats y récords; y globales: cuentas, trivias, resoluciones y apariencia.
Si el disco no está disponible, la app sigue en memoria sin fallar
(`lib/core/storage/local_store.dart`).

## Estructura

```
lib/core/       tema, widgets reutilizables, rutas, inyección, almacenamiento
lib/features/   auth · dashboard (admin/operador) · client · settings
```

Para pasar a un backend real, reemplaza `MockAuthRepository` y
`MockDashboardRepository` en `lib/core/di/injector.dart`.
