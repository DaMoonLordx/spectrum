# Foto de perfil · historial en tu perfil · chat con amigos · borrar chats

## Instalar
1. Supabase → SQL Editor → ejecuta `supabase/chats_y_fotos.sql` (una vez; es repetible).
2. Copia los archivos de este paquete sobre tu proyecto.
3. En la terminal: `flutter pub get` (se agregó `image_picker`).
4. Corre con `flutter run --dart-define-from-file=claves.json`.

## 1. Foto de perfil
- Perfil → Editar perfil → toca tu foto o **Cambiar foto**: galería, cámara
  (solo celular) o **Quitar foto**.
- Se guarda en Supabase Storage (bucket público `avatars`, 2 MB máx., JPG/PNG/WebP),
  siempre en tu propia carpeta: nadie puede cambiar la foto de otra persona.
- Se ve en todos lados: inicio, ajustes, perfil, chats, amigos, ranking, etc.
  Quien no tiene foto sigue viendo su inicial de color.
- Las fotos son públicas por dirección: cualquiera que tenga el enlace exacto
  puede verla. No pongas fotos que no quieras mostrar.

## 2. Historial de música en tu perfil
Perfil → debajo de tus canciones favoritas: **"Así te ven tus amigos"** con
lo que suena ahora, el historial y el interruptor *Mostrar lo que escucho*.
(Aparece cuando conectaste tu app de música, Last.fm.)

## 3. Mensajes con amigos
- Perfil de un amigo → **Enviar mensaje**.
- Amigos → menú ⋮ de un amigo → **Enviar mensaje**.
- Los chats con amigos y con conexiones aparecen juntos en la pestaña **Chats**.
- Si ya eran conexión, se usa el mismo chat (no se duplica).
- Llegan en tiempo real y generan la notificación, igual que los demás.

## 4. Borrar conversaciones
- En la pestaña Chats: menú ⋮ de la conversación → **Eliminar conversación**.
- Dentro del chat: menú ⋮ arriba a la derecha.
- Se borra **solo para ti**: la otra persona conserva sus mensajes. Si te
  vuelve a escribir, el chat reaparece solo con los mensajes nuevos.
