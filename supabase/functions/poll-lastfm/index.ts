// Edge Function "poll-lastfm" (ahora usa ListenBrainz, sin clave): cada minuto revisa qué está
// escuchando cada persona y lo guarda (ahora mismo + historial), aunque su
// app de Spectrum esté cerrada.
//
// La llama pg_cron (ver supabase/cron_escuchando.sql). Está protegida con un
// secreto compartido en el encabezado x-cron-secret.
import { createClient } from "jsr:@supabase/supabase-js@2";

const CRON_SECRET = Deno.env.get("CRON_SECRET") ?? "";
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

const BATCH = 100; // personas por minuto
const PARALLEL = 5; // consultas a ListenBrainz a la vez
const LB = "https://api.listenbrainz.org/1";
const HEADERS = { "User-Agent": "Spectrum/1.0" };

// deno-lint-ignore no-explicit-any
type Json = any;

function text(v: Json): string {
  if (v && typeof v === "object") return String(v["#text"] ?? v["name"] ?? "").trim();
  return String(v ?? "").trim();
}

function cover(meta: Json): string | null {
  const m = meta?.mbid_mapping;
  const mbid = m?.caa_release_mbid ?? m?.release_mbid ?? meta?.additional_info?.release_mbid;
  return mbid ? `https://coverartarchive.org/release/${mbid}/front-250` : null;
}

function song(l: Json) {
  const meta = l?.track_metadata ?? {};
  const title = text(meta.track_name);
  const artist = text(meta.artist_name);
  if (!title || !artist) return null;
  const c = cover(meta);
  return { title, artist, ...(c ? { cover: c } : {}) };
}

async function lb(path: string) {
  const res = await fetch(`${LB}${path}`, { headers: HEADERS, signal: AbortSignal.timeout(10_000) });
  if (res.status === 404) throw new Error("lb 404");
  if (!res.ok) throw new Error(`lb ${res.status}`);
  return await res.json();
}

async function recent(user: string) {
  const u = encodeURIComponent(user);
  // "Sonando ahora" es opcional: si falla, igual se guarda el historial.
  const [playing, listens] = await Promise.all([
    lb(`/user/${u}/playing-now`).catch(() => null),
    lb(`/user/${u}/listens?count=10`),
  ]);
  const now = song(playing?.payload?.listens?.[0]);
  const tracks: Json[] = [];
  for (const l of listens?.payload?.listens ?? []) {
    const s = song(l);
    if (s && l.listened_at) tracks.push({ ...s, played_at: Number(l.listened_at) });
  }
  return { now, tracks };
}

Deno.serve(async (req) => {
  if (!CRON_SECRET || req.headers.get("x-cron-secret") !== CRON_SECRET) {
    return new Response("unauthorized", { status: 401 });
  }

  const admin = createClient(SUPABASE_URL, SERVICE_KEY);
  const { data: targets, error } = await admin.rpc("listening_poll_targets", { p_limit: BATCH });
  if (error) return new Response(error.message, { status: 500 });

  let ok = 0;
  let failed = 0;
  const list = (targets ?? []) as { user_id: string; username: string }[];
  for (let i = 0; i < list.length; i += PARALLEL) {
    await Promise.all(list.slice(i, i + PARALLEL).map(async (t) => {
      try {
        const { now, tracks } = await recent(t.username);
        const { error: e } = await admin.rpc("apply_listening", {
          p_user: t.user_id,
          p_now: now,
          p_tracks: tracks,
        });
        if (e) throw new Error(e.message);
        ok++;
      } catch (e) {
        failed++;
        console.log(`poll-lastfm: ${t.username} -> ${e instanceof Error ? e.message : e}`);
        // Para que una cuenta con problemas no bloquee a las demás.
        await admin.rpc("mark_listening_polled", { p_user: t.user_id });
      }
    }));
  }
  return new Response(JSON.stringify({ checked: list.length, ok, failed }), {
    headers: { "Content-Type": "application/json" },
  });
});
