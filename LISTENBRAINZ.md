# Conectar la app de música de cada persona (ListenBrainz)

Last.fm cambió sus términos y condiciones de API, así que Spectrum ahora usa
**ListenBrainz** (de MetaBrainz) como puente. Es gratis, abierto, **no necesita
claves ni registrar una app** y no tiene límite de usuarios.

Cada persona conecta **su** usuario de ListenBrainz, que recibe lo que escucha
en Spotify, YouTube Music, Apple Music, Deezer u otras apps. Spectrum lee su
historial y sus artistas más escuchados.

## Para ti (administrador)
1. En Supabase ejecuta `supabase/listenbrainz.sql` (una vez). Las tablas y
   funciones siguen llamándose `lastfm_*` para no romper lo ya creado.
2. Vuelve a desplegar la función: `supabase functions deploy poll-lastfm`.
   Ya no necesita el secreto `LASTFM_API_KEY` (puedes borrarlo).
3. Quita `LASTFM_API_KEY` y `LASTFM_SHARED_SECRET` de `claves.json` (ya no se usan).

## Lo que hace cada usuario
**Perfil → 🎧 Tu app de música**:
1. Crear cuenta gratis en https://musicbrainz.org/register (las cuentas de ListenBrainz son de MusicBrainz) y entrar a https://listenbrainz.org con ella.
2. Conectar su app de música:
   - **Spotify:** listenbrainz.org → Configuración → *Conectar servicios* → Spotify.
   - **YouTube Music, Apple Music, Deezer u otras (Android):** instalar un
     "scrobbler" gratuito como *Pano Scrobbler* y elegir ListenBrainz.
   - Si ya usaba Last.fm, ListenBrainz puede **importar el historial** (Configuración → Importar).
3. En Spectrum escribir su usuario y pulsar **Conectar con ListenBrainz**.

Quienes estaban conectados con Last.fm deben volver a conectar con su usuario
de ListenBrainz.

## Notas
- El historial de escuchas es público por defecto; si lo ocultan, Spectrum no puede leerlo.
- Las estadísticas (artistas/canciones más escuchados) las calcula ListenBrainz
  y pueden tardar en aparecer en cuentas nuevas.

## Cómo volver a desplegar la función `poll-lastfm`
Con la CLI de Supabase, desde la carpeta del proyecto:
```bash
npm i -g supabase            # o: brew install supabase/tap/supabase
supabase login
supabase link --project-ref zdusfqwrxttzrmvpfqnl
supabase functions deploy poll-lastfm --no-verify-jwt
```
Sin CLI: Supabase → Edge Functions → `poll-lastfm` → Editor, pega el contenido de
`supabase/functions/poll-lastfm/index.ts` y pulsa *Deploy*.
