# Novedades V3

## Para instalarlas
1. Copia TODO este proyecto sobre el tuyo y corre `flutter pub get` y `flutter analyze`.
2. Supabase → SQL Editor: ejecuta `supabase/novedades_v3.sql` (se puede repetir).
   Si algún día vuelves a correr `juegos_amigos.sql`, corre después `arreglar_duplicados.sql`
   y de nuevo `novedades_v3.sql` (esos archivos recrean la versión vieja de `submit_game_score`).
3. Compila de nuevo (cambió código nativo de Android).

## Qué hay
- **Feed** (Inicio): debajo de las tarjetas. Publicar un pensamiento (280 caracteres) con una canción
  opcional, "me gusta", borrar lo tuyo. Solo lo ven tú y tus amigos; se oculta lo de personas bloqueadas.
  Límites: 1 publicación cada 15 s y 30 al día.
- **Reportar y bloquear**: menú ⋮ en cada publicación y en el perfil de una persona.
  Los reportes llegan a la pestaña **Reportes** de operadores y administradores
  (acciones: advertir, retirar publicación, suspender 7 días, sin infracción) y quedan en **Historial**.
  Bloquear es real (servidor) y se gestiona en Ajustes → Privacidad → Bloqueados.
- **Trivias**: 104 preguntas generales (antes 12), opciones mezcladas, sin repetir dentro de la partida
  y priorizando las que no has acertado. Una pregunta acertada en los últimos 7 días ya no suma puntos
  (lo valida el servidor). Tope de 3000 puntos por día.
- **Tienda**: 30 recompensas nuevas (10 marcos y 20 insignias, de 80 a 1200 monedas).
- **Coincidencias**: "Tu mejor sintonía" (ranking de amigos), filtros Todo/Canciones/Artistas,
  orden por popularidad y recencia, y toque en un amigo para abrir su perfil.
## Escuchando ahora, widget y enlaces a Spotify (V5)
- Ejecuta también `supabase/novedades_v5.sql` (canciones recibidas para el widget).
- **Detección sin Pano ni permisos especiales**: Spotify avisa qué suena si activas
  "Device Broadcast Status" en sus ajustes. Spectrum recibe ese aviso (MediaBroadcasts.kt), por eso
  el APK se instala sin que Play Protect lo bloquee. Funciona mientras el proceso de Spectrum esté vivo.
- **Opcional, solo para tu celular** (YouTube Music, Apple Music…): compila con el servicio de
  "Acceso a notificaciones":
  ```
  $env:CON_NOTIFICACIONES="1"; flutter build apk --release --split-per-abi --dart-define-from-file=claves.json; Remove-Item Env:CON_NOTIFICACIONES
  ```
  Instálalo por cable (`flutter install --release`); por WhatsApp o navegador Play Protect lo bloquea.
- **Widget de la pantalla principal** (Android): mantén presionado el inicio → Widgets → Spectrum.
  Muestra las 3 personas con más sintonía y las últimas 2 canciones que te mandaron (tócalas para
  abrirlas en Spotify). Se actualiza al abrir la app, al volver a ella y cada 15 min mientras siga viva.
- **Botón "abrir en Spotify"** en Escuchando ahora, historial, canciones favoritas, feed y coincidencias.
  Tocar la foto de un artista (o su nombre en Coincidencias) abre al artista en Spotify.

## Comentarios en el feed (V4)
- Ejecuta también `supabase/novedades_v4.sql` (después de `novedades_v3.sql`).
- Cada publicación tiene un botón "Comentar" con el contador. Abre una hoja con los comentarios
  (200 caracteres, 1 cada 5 s, 80 al día). Solo comentan quienes pueden ver la publicación.
- Borran un comentario su autor y el autor de la publicación. Cualquiera puede reportar o bloquear
  a quien comentó; moderación ve el comentario en **Reportes** y "Retirar publicación" lo oculta.
