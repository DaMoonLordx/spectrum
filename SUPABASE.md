# Conectar Spectrum a Supabase

## 1. Crear el proyecto
1. Entra a https://supabase.com → **New project** (guarda la contraseña de la base).
2. **SQL Editor → New query**: ejecuta estos archivos de la carpeta
   `supabase/`, **uno por uno y en este orden** (pega todo el archivo y pulsa
   **Run**; cada uno debe terminar sin errores):

   | # | Archivo | Para qué |
   |---|---|---|
   | 1 | `schema.sql` | Tablas, seguridad y funciones base (solo la primera vez) |
   | 2 | `fix_grants.sql` | Permisos para la app |
   | 3 | `admin_users.sql` | Panel de administración |
   | 4 | `social.sql` | Perfil musical, Descubrir, conexiones y chat |
   | 5 | `musica_real.sql` | Canciones, artistas y géneros reales de Spotify |
   | 6 | `juegos_amigos.sql` | Amigos, puntos, temporadas de 12 h, monedas, tienda y coincidencias |
   | 7 | `lastfm.sql` | La app de música de cada persona (Last.fm): historial, compatibilidad y coincidencias |
   | 8 | `novedades.sql` | Más modos de juego, perfil de amigos/conexiones y notificaciones |

   Del 2 al 8 se pueden volver a correr sin problema. **Si ya tenías la base
   creada, basta con correr `novedades.sql`** para tener lo último.

   Si un archivo marca error, copia el mensaje completo y envíamelo.

   **¿La app dice "PGRST203" o "Could not choose the best candidate
   function"?** Quedaron dos versiones de una función. Ejecuta
   `supabase/arreglar_duplicados.sql` y después vuelve a correr del 4 al 7.
   (`social.sql` ya incluye esta limpieza.)

   **¿La app dice "42P10" o "no unique or exclusion constraint matching the
   ON CONFLICT"?** Tus tablas vienen de una versión vieja del esquema. Ejecuta
   `supabase/arreglar_restricciones.sql` y después vuelve a correr
   `musica_real.sql`, `juegos_amigos.sql` y `lastfm.sql`.

## 2. Configurar la autenticación (Authentication → Providers → Email)
- Desarrollo: desactiva **Confirm email** para probar rápido.
- Producción: déjalo activo y configura un SMTP propio (Authentication → SMTP).
- **Password**: mínimo 8 caracteres (Authentication → Policies / Sign In).
- En **URL Configuration** pon tu *Site URL* (para el correo de recuperar acceso).

## 3. Copiar las claves (Project Settings → API)
- `Project URL` y la clave **anon public**. NUNCA uses `service_role` en la app.

## 4. Correr la app
```bash
flutter pub get
flutter run --dart-define-from-file=claves.json
```
(Pon `SUPABASE_URL` y `SUPABASE_ANON_KEY` en `claves.json`, junto con las de
Spotify; ver `SPOTIFY.md`.)
Sin las claves la app corre en modo demostración (datos locales).

## 5. Primer administrador
Regístrate en la app y luego, en el SQL Editor:
```sql
update public.profiles set role = 'administrador' where email = 'tu@correo.com';
```
Los registros nuevos siempre son "cliente"; los roles admin/operador los asigna
un administrador (función `admin_set_user`).

## Estado de la migración
| Parte | Estado |
|---|---|
| Esquema, RLS, funciones (descubrir, conexiones, chat, bloqueos, reportes, juegos, derechos de datos) | Listo en `schema.sql` |
| Panel de administración: listar, activar/desactivar y eliminar usuarios (ejecuta `supabase/admin_users.sql` una vez) | **Conectado a Supabase** |
| Registro, login, cuentas inactivas/suspendidas, recuperar acceso, cambio de contraseña, eliminar cuenta, límite de intentos | **Conectado a Supabase** |
| Perfil musical, Descubrir (Me gusta / Pasar), conexiones mutuas y chat en tiempo real (ejecuta `supabase/social.sql` una vez) | **Conectado a Supabase** |
| Canciones reales (Spotify) en perfil, comparación y chat (ejecuta `supabase/musica_real.sql` una vez) | **Conectado a Supabase** |
| Amigos, ranking por temporada de 12 h, monedas, tienda y coincidencias (`supabase/juegos_amigos.sql`) | **Conectado a Supabase** |
| Ajustes, bloquear/reportar, juegos, trivias, reportes y moderación | Siguiente entrega (aún local) |
