# Conectar Spectrum con Spotify

La app usa la **API oficial de Spotify** para buscar canciones, artistas,
portadas y abrir las canciones en Spotify.

- Las personas que usan Spectrum **no inician sesión en Spotify** y **no
  necesitan Premium**. La app pide el catálogo con *sus propias* claves
  (flujo "Client Credentials"), así que el límite de 5 usuarios del modo
  desarrollo no aplica.
- Solo la cuenta que **crea la app** en Spotify necesita **Premium activo**
  (regla de Spotify desde febrero de 2026). Si el Premium se vence, la búsqueda
  deja de funcionar hasta renovarlo.
- Spotify ya no da audio de 30 s a apps nuevas. El ▶ y "Adivina la canción"
  buscan la **misma grabación en Deezer** con su código ISRC (gratis, sin clave).

## 1. Crear la app en Spotify
1. Entra a https://developer.spotify.com/dashboard con tu cuenta **Premium**.
2. **Create app**:
   - *App name*: Spectrum · *Description*: Proyecto escolar.
   - *Redirect URI*: `http://127.0.0.1:8888/callback` (Spotify lo pide, pero la
     app no lo usa).
   - En *Which API/SDKs* marca **Web API**.
   - Acepta los términos y guarda.
3. Entra a la app → **Settings** → copia el **Client ID** y, con
   *View client secret*, el **Client secret**.

## 2. Poner las claves
Copia `claves.example.json` como `claves.json` (está en `.gitignore`, no se
sube a GitHub) y pega tus datos:

```json
{
  "SPOTIFY_CLIENT_ID": "tu_client_id",
  "SPOTIFY_CLIENT_SECRET": "tu_client_secret",
  "SUPABASE_URL": "https://TU-PROYECTO.supabase.co",
  "SUPABASE_ANON_KEY": "tu_clave_anon"
}
```
(Si todavía no usas Supabase, deja esas dos en `""`.)

## 3. Correr
```bash
flutter pub get
flutter run --dart-define-from-file=claves.json
```
En Android Studio: *Run → Edit Configurations → Additional run args* →
`--dart-define-from-file=claves.json`.

Corre la app en **Android o Windows**. En el navegador (Chrome) no funciona,
porque ni Spotify (para pedir el acceso) ni Deezer permiten esas llamadas desde una página web.

## Límites que hay que saber
- La búsqueda de Spotify da máximo 10 resultados por llamada; la app pide
  varias páginas.
- Spotify ya no da listas de éxitos a apps nuevas. "Populares" = canciones
  de este año y el anterior (el buscador las ordena por popularidad), y por
  género con el filtro `genre:"..."` de Spotify.
- Si aparece "Spotify pidió esperar", se hicieron demasiadas búsquedas
  seguidas; la app guarda resultados 10 minutos para evitarlo.
- **Seguridad:** el *client secret* va dentro de la app. Para un proyecto
  escolar está bien; en una app pública se movería a una función del servidor
  (por ejemplo una Edge Function de Supabase).
