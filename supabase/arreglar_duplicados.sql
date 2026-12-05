-- =============================================================================
-- ARREGLAR FUNCIONES REPETIDAS (error PGRST203: "Could not choose the best
-- candidate function").
--
-- Pasa cuando en la base quedaron dos versiones de una misma función con
-- parámetros distintos (por ejemplo save_music_profile con p_artists text[]
-- y otra con p_artists jsonb). Supabase no sabe cuál usar y la app falla al
-- guardar el perfil, dar ♥ o mandar mensajes.
--
-- Este script borra SOLO las versiones que no son las que usa la app.
-- Es seguro correrlo varias veces. Después vuelve a correr, en orden:
-- social.sql, musica_real.sql, juegos_amigos.sql y lastfm.sql.
-- =============================================================================
do $$
declare
  esperadas constant jsonb := '{
    "save_music_profile":     "text, text, text, text, text[], text[], jsonb, text[], boolean",
    "my_music_profile":       "",
    "my_connections":         "",
    "get_messages":           "uuid, integer",
    "send_message":           "uuid, text, text, text",
    "send_song":              "uuid, jsonb",
    "discover_candidates":    "integer, integer, integer",
    "get_public_profile":     "uuid",
    "react":                  "uuid, reaction_kind",
    "mark_read":              "uuid",
    "upsert_artist":          "text, text, text",
    "upsert_song":            "jsonb",
    "song_json":              "bigint",
    "compat":                 "uuid, uuid",
    "submit_game_score":      "text, integer, integer, text, text[]",
    "game_status":            "",
    "claim_season_rewards":   "",
    "leaderboard":            "text",
    "search_people":          "text",
    "send_friend_request":    "uuid",
    "respond_friend_request": "uuid, boolean",
    "remove_friend":          "uuid",
    "my_friends":             "",
    "shop_items":             "",
    "redeem_item":            "text",
    "equip_item":             "text",
    "record_listen":          "jsonb",
    "friend_coincidences":    "",
    "link_lastfm":            "text",
    "unlink_lastfm":          "",
    "my_lastfm":              "",
    "sync_lastfm":            "jsonb, jsonb",
    "person_profile":         "uuid",
    "my_notifications":       "integer",
    "mark_notifications_read": "bigint[]"
  }'::jsonb;
  f record;
begin
  for f in
    select p.oid::regprocedure as firma, p.proname, oidvectortypes(p.proargtypes) as tipos
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and esperadas ? p.proname
  loop
    if f.tipos <> esperadas ->> f.proname then
      raise notice 'Borrando versión repetida: %', f.firma;
      execute format('drop function %s', f.firma);
    end if;
  end loop;
end $$;
