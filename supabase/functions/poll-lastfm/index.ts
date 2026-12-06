// Edge Function: poll-lastfm
//
// Función ejecutada automáticamente por pg_cron cada minuto.
//
// Objetivo:
// - Consultar ListenBrainz para saber qué está escuchando cada usuario.
// - Guardar la canción actual ("sonando ahora").
// - Guardar el historial reciente de reproducciones.
// - Funcionar incluso si la aplicación Spectrum está cerrada.
//
// Seguridad:
// - Solo puede ejecutarse desde pg_cron.
// - Requiere el encabezado x-cron-secret con el valor correcto.
//
// Dependencias:
// - Supabase (base de datos y RPC).
// - ListenBrainz (fuente de datos musicales).
import { createClient } from "jsr:@supabase/supabase-js@2";

// Secreto compartido utilizado para autorizar la ejecución.
const CRON_SECRET = Deno.env.get("CRON_SECRET") ?? "";

// URL del proyecto Supabase.
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";

// Service Role Key para operaciones administrativas.
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

// Cantidad máxima de usuarios procesados en cada ejecución.
const BATCH = 100;

// Número máximo de consultas paralelas a ListenBrainz.
const PARALLEL = 5;

// URL base de la API de ListenBrainz.
const LB = "https://api.listenbrainz.org/1";

// Encabezados enviados a ListenBrainz.
const HEADERS = {
  "User-Agent": "Spectrum/1.0",
};

// Tipo genérico para estructuras JSON.
// deno-lint-ignore no-explicit-any
type Json = any;

//
// Convierte distintos formatos de datos a texto limpio.
//
function text(v: Json): string {
  if (v && typeof v === "object") {
    return String(
      v["#text"] ??
      v["name"] ??
      "",
    ).trim();
  }

  return String(v ?? "").trim();
}

//
// Obtiene la portada de un álbum desde Cover Art Archive.
//
// Utiliza los MBID proporcionados por ListenBrainz.
//
function cover(meta: Json): string | null {
  const m = meta?.mbid_mapping;

  const mbid =
    m?.caa_release_mbid ??
    m?.release_mbid ??
    meta?.additional_info?.release_mbid;

  return mbid
    ? `https://coverartarchive.org/release/${mbid}/front-250`
    : null;
}

//
// Convierte un registro de ListenBrainz en un objeto
// simple de canción.
//
function song(l: Json) {
  const meta = l?.track_metadata ?? {};

  const title = text(meta.track_name);
  const artist = text(meta.artist_name);

  // Una canción debe tener título y artista.
  if (!title || !artist) {
    return null;
  }

  const c = cover(meta);

  return {
    title,
    artist,
    ...(c ? { cover: c } : {}),
  };
}

//
// Realiza una petición a ListenBrainz.
//
async function lb(path: string) {
  const res = await fetch(
    `${LB}${path}`,
    {
      headers: HEADERS,

      // Timeout de 10 segundos.
      signal: AbortSignal.timeout(10_000),
    },
  );

  if (res.status === 404) {
    throw new Error("lb 404");
  }

  if (!res.ok) {
    throw new Error(`lb ${res.status}`);
  }

  return await res.json();
}

//
// Obtiene:
// - La canción actual.
// - El historial reciente.
//
// Para un usuario específico de ListenBrainz.
//
async function recent(user: string) {
  const u = encodeURIComponent(user);

  const [playing, listens] =
    await Promise.all([

      // Intento de obtener la canción actual.
      // Si falla, el historial sigue procesándose.
      lb(`/user/${u}/playing-now`)
        .catch(() => null),

      // Últimas escuchas.
      lb(`/user/${u}/listens?count=10`),
    ]);

  const now = song(
    playing?.payload?.listens?.[0],
  );

  const tracks: Json[] = [];

  for (const l of listens?.payload?.listens ?? []) {
    const s = song(l);

    if (s && l.listened_at) {
      tracks.push({
        ...s,
        played_at: Number(l.listened_at),
      });
    }
  }

  return {
    now,
    tracks,
  };
}

//
// Punto de entrada principal de la Edge Function.
//
Deno.serve(async (req) => {

  // -------------------------------------------------------------------------
  // Verificación de seguridad
  // -------------------------------------------------------------------------
  if (
    !CRON_SECRET ||
    req.headers.get("x-cron-secret") !== CRON_SECRET
  ) {
    return new Response(
      "unauthorized",
      { status: 401 },
    );
  }

  // Cliente con privilegios administrativos.
  const admin = createClient(
    SUPABASE_URL,
    SERVICE_KEY,
  );

  // Obtiene usuarios pendientes de actualizar.
  const {
    data: targets,
    error,
  } = await admin.rpc(
    "listening_poll_targets",
    {
      p_limit: BATCH,
    },
  );

  if (error) {
    return new Response(
      error.message,
      { status: 500 },
    );
  }

  let ok = 0;
  let failed = 0;

  const list =
    (targets ?? []) as {
      user_id: string;
      username: string;
    }[];

  // -------------------------------------------------------------------------
  // Procesamiento por bloques
  // -------------------------------------------------------------------------
  for (
    let i = 0;
    i < list.length;
    i += PARALLEL
  ) {
    await Promise.all(

      list
        .slice(i, i + PARALLEL)
        .map(async (t) => {

          try {

            // Obtiene información musical reciente.
            const {
              now,
              tracks,
            } = await recent(
              t.username,
            );

            // Guarda datos en la base.
            const { error: e } =
              await admin.rpc(
                "apply_listening",
                {
                  p_user: t.user_id,
                  p_now: now,
                  p_tracks: tracks,
                },
              );

            if (e) {
              throw new Error(
                e.message,
              );
            }

            ok++;

          } catch (e) {

            failed++;

            console.log(
              `poll-lastfm: ${t.username} -> ${
                e instanceof Error
                  ? e.message
                  : e
              }`,
            );

            // Marca al usuario como procesado
            // para evitar que bloquee futuras ejecuciones.
            await admin.rpc(
              "mark_listening_polled",
              {
                p_user: t.user_id,
              },
            );
          }
        }),
    );
  }

  // -------------------------------------------------------------------------
  // Respuesta final
  // -------------------------------------------------------------------------
  return new Response(
    JSON.stringify({
      checked: list.length,
      ok,
      failed,
    }),
    {
      headers: {
        "Content-Type":
          "application/json",
      },
    },
  );
});
