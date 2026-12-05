# Escuchando ahora + historial

Tus amigos y conexiones ven **qué estás escuchando ahora** y tu **historial de
canciones** en tu perfil. La música sale de ListenBrainz (ver `LISTENBRAINZ.md`).

## Instalar
1. En Supabase → SQL Editor, ejecuta `supabase/escuchando.sql` (después de
   `novedades.sql`). Es repetible.
2. Copia los archivos de este paquete sobre tu proyecto y corre
   `flutter run --dart-define-from-file=claves.json`.

## Cómo funciona
- Mientras Spectrum está **abierta**, cada ~45 s revisa en ListenBrainz qué suena y
  lo avisa al servidor. También sube las canciones nuevas al historial con su
  hora exacta.
- Quien abre tu perfil (si es tu amigo o conexión) ve: tarjeta **Escuchando
  ahora** con la portada y el ▶, y debajo el **Historial** ("hace 5 min"...).
- Se actualiza solo cada 20 s mientras esa pantalla está abierta.
- Tu propio perfil: **Perfil → 🎧 Tu app de música** muestra "Así te ven tus
  amigos" y el interruptor **Mostrar lo que escucho** (apágalo y desaparece
  al instante, incluido lo que antes mostraba "Escuchando últimamente").

## Privacidad
- Solo ven esto tú, tus amigos aceptados y tus conexiones. Nadie más.
- No se muestra si hay un bloqueo entre ustedes.
- Se guarda hasta 90 días de historial. Al desconectar ListenBrainz se borra.

## Que funcione con la app cerrada (servidor)
Sin esto, solo se actualiza con Spectrum abierta. Con esto, **el servidor
revisa ListenBrainz cada minuto** de todas las personas que lo permiten.

1. **SQL:** ejecuta `supabase/segundo_plano.sql` en el SQL Editor.
2. **Función:** Supabase → *Edge Functions* → *Deploy a new function* → *Via
   Editor*. Ponle el nombre exacto `poll-lastfm`, pega el contenido de
   `supabase/functions/poll-lastfm/index.ts` y despliega.
   - En los ajustes de la función **desactiva "Verify JWT"** (la protege un
     secreto, no un usuario).
3. **Secretos:** Edge Functions → *Secrets* → agrega:
   - `CRON_SECRET` = una clave larga inventada por ti (ej. 30 letras y números).
   - (`SUPABASE_URL` y `SUPABASE_SERVICE_ROLE_KEY` ya vienen solas.)
4. **Programarlo:** abre `supabase/cron_escuchando.sql`, cambia
   `TU-PROYECTO` por el de tu URL y `PON_AQUI_TU_SECRETO` por tu
   `CRON_SECRET`, y ejecútalo. No subas ese archivo ya editado a GitHub.
5. **Verifica:** espera 2 minutos y corre
   `select * from cron.job_run_details order by start_time desc limit 5;`
   (debe decir *succeeded*). También puedes ver los registros de la función.

Lo que hace: cada minuto revisa hasta 100 personas (las más atrasadas
primero), guarda lo que suena y las escuchas nuevas del historial, y cuando ya
no suena nada lo quita al instante. A quien apagó "Mostrar lo que escucho" no
se le revisa nada.

## Límites
- Retraso de ListenBrainz: Spotify le avisa con unos segundos o minutos de
  retraso, y la revisión es cada minuto. "Ahora" puede ir 1-2 min atrasado.
- ListenBrainz a veces tarda en quitar "sonando ahora" cuando pausas.
- Con Spectrum abierta además se revisa cada ~45 s (más rápido).
- Hasta 100 personas por minuto. Si crece mucho, se sube `BATCH` en la función.
- ListenBrainz no necesita clave. Si el historial de la persona no es público, no aparecerá nada.
