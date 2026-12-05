-- =============================================================================
-- ARREGLOS DE "ESCUCHANDO AHORA" E HISTORIAL (versión ListenBrainz).
--
-- Ejecuta este archivo UNA vez en el SQL Editor de Supabase, después de
-- escuchando.sql, segundo_plano.sql y listenbrainz.sql. Es repetible.
--
-- Antes, una sola canción "rara" en lo que subía ListenBrainz hacía fallar TODA
-- la operación (y con ella "escuchando ahora"). Ahora cada fila se procesa por
-- separado: si una falla, se salta y las demás sí se guardan.
-- =============================================================================

-- Registrar una canción: si el id externo ya lo tiene otra fila, se guarda sin él.
create or replace function public.upsert_song(p jsonb)
returns bigint language plpgsql security definer set search_path = public as $$
declare
  aid   bigint;
  sid   bigint;
  t     text := left(trim(coalesce(p ->> 'title', '')), 200);
  ext   text := case when p ->> 'id' ~ '^[A-Za-z0-9]{1,40}$' then p ->> 'id' end;
  code  text := case when upper(p ->> 'isrc') ~ '^[A-Z0-9]{12}$' then upper(p ->> 'isrc') end;
  cover text := case when p ->> 'cover' like 'https://%' and char_length(p ->> 'cover') < 500
                     then p ->> 'cover' end;
begin
  if t = '' or trim(coalesce(p ->> 'artist', '')) = '' then return null; end if;
  aid := upsert_artist(p ->> 'artist', p ->> 'artist_id');
  if aid is null then return null; end if;
  begin
    insert into songs (title, artist_id, external_id, isrc, cover_url)
    values (t, aid, ext, code, cover)
    on conflict (title, artist_id) do update set
      external_id = coalesce(excluded.external_id, songs.external_id),
      isrc        = coalesce(excluded.isrc, songs.isrc),
      cover_url   = coalesce(excluded.cover_url, songs.cover_url)
    returning id into sid;
  exception when others then
    -- Reintento sin los datos opcionales (id, isrc) que pudieron chocar.
    insert into songs (title, artist_id, cover_url)
    values (t, aid, cover)
    on conflict (title, artist_id) do update set
      cover_url = coalesce(excluded.cover_url, songs.cover_url)
    returning id into sid;
  end;
  return sid;
end $$;

-- Subir historial (desde la app): una fila mala no tumba las demás.
create or replace function public.sync_listen_history(p_tracks jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  j jsonb; sid bigint; t timestamptz; n int := 0;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from lastfm_links where user_id = me) then
    raise exception 'Primero conecta tu app de música';
  end if;
  for j in select value from jsonb_array_elements(coalesce(p_tracks, '[]'::jsonb)) limit 200 loop
    begin
      t := to_timestamp((j ->> 'played_at')::bigint);
      continue when t is null or t > now() + interval '5 minutes' or t < now() - interval '90 days';
      sid := upsert_song(j);
      continue when sid is null;
      insert into listen_history (user_id, song_id, played_at) values (me, sid, t)
      on conflict do nothing;
      if found then n := n + 1; end if;
    exception when others then
      null; -- se salta esta escucha
    end;
  end loop;
  delete from listen_history where user_id = me and played_at < now() - interval '90 days';
  return n;
end $$;

-- Lo que suena ahora (desde la app): acepta cualquier canción válida.
create or replace function public.set_now_playing(p_song jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); sid bigint;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if p_song is null or p_song = 'null'::jsonb then
    delete from now_playing where user_id = me;
    return;
  end if;
  if not exists (select 1 from lastfm_links where user_id = me) then
    raise exception 'Primero conecta tu app de música';
  end if;
  sid := upsert_song(p_song);
  if sid is null then return; end if;
  insert into now_playing (user_id, song_id) values (me, sid)
  on conflict (user_id) do update set
    started_at = case when now_playing.song_id = excluded.song_id
                       and now_playing.updated_at > now() - interval '10 minutes'
                      then now_playing.started_at else now() end,
    song_id    = excluded.song_id,
    updated_at = now();
end $$;

-- Lo que aplica el servidor cada minuto (función poll-lastfm).
create or replace function public.apply_listening(p_user uuid, p_now jsonb, p_tracks jsonb)
returns void language plpgsql security definer set search_path = public as $$
declare
  j jsonb; sid bigint; t timestamptz;
begin
  update lastfm_links set last_poll = now() where user_id = p_user;
  if not exists (select 1 from lastfm_links where user_id = p_user) then return; end if;
  if not coalesce((select share_listening from user_settings where user_id = p_user), true) then
    delete from now_playing where user_id = p_user;
    return;
  end if;

  if p_now is null or p_now = 'null'::jsonb then
    delete from now_playing where user_id = p_user;
  else
    sid := upsert_song(p_now);
    if sid is not null then
      insert into now_playing (user_id, song_id) values (p_user, sid)
      on conflict (user_id) do update set
        started_at = case when now_playing.song_id = excluded.song_id
                           and now_playing.updated_at > now() - interval '10 minutes'
                          then now_playing.started_at else now() end,
        song_id    = excluded.song_id,
        updated_at = now();
    end if;
  end if;

  for j in select value from jsonb_array_elements(coalesce(p_tracks, '[]'::jsonb)) limit 20 loop
    begin
      t := to_timestamp((j ->> 'played_at')::bigint);
      continue when t is null or t > now() + interval '5 minutes' or t < now() - interval '90 days';
      sid := upsert_song(j);
      continue when sid is null;
      insert into listen_history (user_id, song_id, played_at) values (p_user, sid, t)
      on conflict do nothing;
    exception when others then
      null;
    end;
  end loop;
end $$;

-- Sincronizar lo escuchado (compatibilidad): una fila mala no tumba las demás.
create or replace function public.sync_lastfm(p_tracks jsonb, p_artists jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  me  uuid := auth.uid();
  j   jsonb;
  sid bigint;
  aid bigint;
  n_tracks int := 0;
  n_artists int := 0;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from lastfm_links where user_id = me) then
    raise exception 'Primero conecta tu app de música';
  end if;

  for j in select value from jsonb_array_elements(coalesce(p_tracks, '[]'::jsonb)) limit 300 loop
    begin
      sid := upsert_song(j);
      continue when sid is null;
      insert into listens (user_id, song_id, plays, listened_at, source)
      values (me, sid, greatest(1, coalesce((j ->> 'plays')::int, 1)),
              coalesce(to_timestamp((j ->> 'last_played')::bigint), now()), 'lastfm')
      on conflict (user_id, song_id) do update set
        plays       = greatest(listens.plays, excluded.plays),
        listened_at = greatest(listens.listened_at, excluded.listened_at);
      n_tracks := n_tracks + 1;
    exception when others then
      null;
    end;
  end loop;

  -- Solo se reemplazan los artistas si llegaron datos nuevos.
  if jsonb_array_length(coalesce(p_artists, '[]'::jsonb)) > 0 then
    delete from listened_artists where user_id = me;
    for j in select value from jsonb_array_elements(p_artists) limit 50 loop
      begin
        aid := upsert_artist(j ->> 'name');
        continue when aid is null;
        insert into listened_artists (user_id, artist_id, plays)
        values (me, aid, greatest(0, coalesce((j ->> 'plays')::int, 0)))
        on conflict (user_id, artist_id) do update set plays = excluded.plays;
        n_artists := n_artists + 1;
      exception when others then
        null;
      end;
    end loop;
  end if;

  update lastfm_links set last_sync = now() where user_id = me;
  return jsonb_build_object('tracks', n_tracks, 'artists', n_artists, 'last_sync', now());
end $$;

-- Permisos (por si se recrearon).
grant execute on function public.sync_listen_history(jsonb) to authenticated;
grant execute on function public.set_now_playing(jsonb) to authenticated;
grant execute on function public.sync_lastfm(jsonb, jsonb) to authenticated;
revoke all on function public.apply_listening(uuid, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.apply_listening(uuid, jsonb, jsonb) to service_role;
revoke all on function public.upsert_song(jsonb) from public, anon, authenticated;
