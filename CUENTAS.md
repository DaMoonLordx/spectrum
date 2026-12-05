# Cuentas, correo, dos pasos, música — lo nuevo

## 0. Instalar
1. Supabase → SQL Editor → ejecuta `supabase/escuchando_arreglos.sql` (una vez; es repetible).
2. Copia los archivos de este paquete sobre tu proyecto y corre `flutter pub get`
   (se agregó `qr_flutter`).
3. Vuelve a desplegar la función `poll-lastfm` con el nuevo `index.ts`
   (Supabase → Edge Functions → poll-lastfm → Code → pega el archivo → Deploy).
   Si no, el servidor sigue con el código viejo y "escuchando ahora" no se actualiza
   con la app cerrada.
4. Plantillas de correo (sección 1) y activar dos pasos en Supabase (sección 4).

## 1. Correo de confirmación bonito + código
Ahora el registro confirma con un **código de 6 dígitos** (no con un enlace):
- Al crear la cuenta aparece una pantalla "Revisa tu correo" (tarjeta con pasos y
  campo del código, reenviar con cuenta regresiva).
- Supabase → **Authentication → Emails → Templates** (o Email Templates): abre cada
  plantilla, pega el HTML de `supabase/email_templates/` y pon el asunto que dice
  el comentario de arriba de cada archivo:
  - `1_confirmar_registro.html` → *Confirm sign up*
  - `2_recuperar_contrasena.html` → *Reset password*
  - `3_reautenticacion.html` → *Reauthentication* (opcional)
- Authentication → Providers → Email: **Confirm email** encendido, **Email OTP
  Length = 6**. (La plantilla usa el código `{{ .Token }}`; no uses `{{ .ConfirmationURL }}`.)
- Importante: con el correo por defecto de Supabase solo llegan correos a
  miembros de tu equipo y con muy pocos por hora. Para tus testers configura
  un SMTP propio (Authentication → Emails → SMTP Settings; Resend o Brevo tienen
  plan gratis).

## 2. Olvidé mi contraseña
Login → **¿Olvidaste tu contraseña?** → correo → código que llega al correo →
contraseña nueva. (Si la cuenta tiene dos pasos, pide también el código de la app.)

## 3. Cambiar contraseña (Cuenta → Contraseña)
Arreglado: ahora el error real se traduce bien ("la nueva debe ser distinta",
"muy débil", sesión expirada...) y, si tienes dos pasos, pide el código de tu app.
Si te falla, la causa exacta queda en la consola de Flutter (`Auth: ...`).

## 4. Verificación en dos pasos (de verdad)
- Supabase → Authentication → **Multi-Factor** (o Sign In / Providers): activa
  **TOTP** (Enroll y Verify).
- Cuenta → **Verificación en dos pasos** → Activar → escanear el QR con Google
  Authenticator / Microsoft Authenticator / Authy → escribir el código.
- Al iniciar sesión pide el código. Desactivarla también pide el código.
- Límites: si pierdes el celular no hay códigos de respaldo (Supabase no los
  ofrece); la verificación la exige la app al iniciar sesión (no bloquea otras
  apps que usen tu mismo proyecto).

## 5. Pantalla "Spectrum funciona con tu música"
Aparece **al crear una cuenta nueva** (antes de llenar el perfil), con los pasos
para crear la cuenta de ListenBrainz y conectar Spotify u otra app, un campo de
usuario y **Conectar**. El botón **Ahora no** siempre está. Se puede conectar
luego en Perfil → Tu app de música.
(Nota: tu proyecto ya cambió de Last.fm a ListenBrainz, por eso explica ListenBrainz.)

## 6. "Escuchando ahora" y "Llenar mi perfil con lo que más escucho"
Qué estaba fallando y qué se corrigió:
- ListenBrainz tarda en calcular las estadísticas de cuentas nuevas y respondía
  "sin datos": el perfil quedaba vacío. Ahora, si no hay estadísticas, se cuentan
  directamente tus últimas escuchas. Además el mensaje dice cuántas canciones y
  artistas se agregaron (antes decía "0" como si hubiera funcionado).
- Un paso que fallaba (historial, estadísticas, una canción rara) tumbaba todo lo
  demás, incluido "escuchando ahora". Ahora cada paso va por separado y el SQL
  nuevo salta las filas malas.
- La función del servidor tenía que volver a desplegarse (paso 0.3).
- Para que "escuchando ahora" sea inmediato conviene un scrobbler (Pano Scrobbler):
  la importación de Spotify de ListenBrainz tarda un poco.

## 7. Artistas favoritos
Al abrir "Añadir artista" ya salen sugerencias: primero tus más escuchados (si
conectaste tu música) y luego artistas populares por género.

---
## Orden para instalar esta versión fusionada
1. Borra tu carpeta `lib/features/auth/presentation/widgets/` si existe (ya no se usa) y copia TODO este proyecto sobre el tuyo.
2. `flutter pub get` (se agregó `qr_flutter`; los assets de `assets/geo/` ya están en pubspec).
3. Supabase → SQL Editor, en este orden (todos repetibles): `listenbrainz.sql`, `ajustes_v2.sql`, `escuchando_arreglos.sql`.
4. Redespliega la función `poll-lastfm` (ver LISTENBRAINZ.md).
5. Plantillas de correo y activar MFA/TOTP: secciones 1 y 4 de arriba.
Falta poner un correo de contacto real en el aviso de privacidad (`lib/core/legal/legal_texts.dart`).
