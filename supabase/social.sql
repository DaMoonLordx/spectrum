-- =============================================================================
-- SOCIAL: perfil musical, Descubrir, conexiones y chat en tiempo real.
-- Ejecuta este archivo UNA vez en el SQL Editor de Supabase (es repetible).
-- Requiere haber ejecutado antes schema.sql y fix_grants.sql.
-- =============================================================================

-- Primero se borran versiones repetidas de funciones (error PGRST203).
-- Es lo mismo que supabase/arreglar_duplicados.sql.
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

-- ---------------------------------------------------------------- Perfil musical
create or replace function public.save_music_profile(
  p_username text, p_city text, p_bio text, p_difficulty text,
  p_genres text[], p_artists text[], p_songs jsonb, p_games text[],
  p_complete boolean default false)
returns void language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'No autenticado'; end if;

  update music_profiles set
    username   = coalesce(nullif(trim(p_username), ''), username),
    city       = trim(coalesce(p_city, '')),
    bio        = trim(coalesce(p_bio, '')),
    difficulty = coalesce(nullif(p_difficulty, ''), 'media')::difficulty_level
  where user_id = me;

  delete from profile_genres where user_id = me;
  insert into profile_genres (user_id, genre_id)
    select distinct me, g.id from genres g where g.name = any (coalesce(p_genres, '{}'));

  delete from profile_artists where user_id = me;
  insert into profile_artists (user_id, artist_id)
    select distinct me, a.id from artists a
    where a.active and a.name = any (coalesce(p_artists, '{}'));

  delete from profile_songs where user_id = me;
  insert into profile_songs (user_id, song_id)
    select distinct me, s.id
    from jsonb_array_elements(coalesce(p_songs, '[]'::jsonb)) e
    join artists a on a.name = e ->> 'artist'
    join songs s on s.artist_id = a.id and s.title = e ->> 'title' and s.active;

  delete from favorite_games where user_id = me;
  insert into favorite_games (user_id, game)
    select distinct me, x::game_type from unnest(coalesce(p_games, '{}')) x;

  if p_complete then perform complete_profile_setup(); end if;
end $$;

create or replace function public.my_music_profile() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'username',   mp.username,
    'city',       mp.city,
    'bio',        mp.bio,
    'difficulty', mp.difficulty,
    'configured', mp.configured,
    'genres',  to_jsonb(array(select g.name from genres g
                 join profile_genres x on x.genre_id = g.id and x.user_id = mp.user_id)),
    'artists', to_jsonb(array(select a.name from artists a
                 join profile_artists x on x.artist_id = a.id and x.user_id = mp.user_id)),
    'songs',   coalesce((select jsonb_agg(jsonb_build_object('title', sg.title, 'artist', ar.name))
                 from songs sg join artists ar on ar.id = sg.artist_id
                 join profile_songs x on x.song_id = sg.id and x.user_id = mp.user_id), '[]'::jsonb),
    'games',   to_jsonb(array(select f.game::text from favorite_games f where f.user_id = mp.user_id)))
  from music_profiles mp where mp.user_id = auth.uid();
$$;

-- ---------------------------------------------------------------- Conexiones
-- Se vuelve a crear con más datos (bio, edad, géneros en común).
drop function if exists public.my_connections();
create function public.my_connections()
returns table (
  connection_id uuid, other_id uuid, other_name text, other_username text,
  other_bio text, other_age int, status connection_status, compatibility int,
  shared_genres text[], conversation_id uuid,
  last_body text, last_song_title text, last_at timestamptz, unread int)
language sql stable security definer set search_path = public as $$
  select k.id, o.id, o.name, mp.username, mp.bio,
         case when s.show_age then extract(year from age(o.birth_date))::int end,
         k.status, compat(auth.uid(), o.id),
         array(select g.name from genres g
               join profile_genres x on x.genre_id = g.id and x.user_id = o.id
               join profile_genres y on y.genre_id = g.id and y.user_id = auth.uid()),
         cv.id, lm.body, sg.title, lm.sent_at,
         coalesce((select count(*)::int from messages m
                   where m.conversation_id = cv.id and m.sender_id <> auth.uid() and m.read_at is null), 0)
  from connections k
  join profiles o on o.id = case when k.user_a = auth.uid() then k.user_b else k.user_a end
  join music_profiles mp on mp.user_id = o.id
  join user_settings s on s.user_id = o.id
  left join conversations cv on cv.connection_id = k.id
  left join lateral (select * from messages m where m.conversation_id = cv.id
                     order by m.sent_at desc limit 1) lm on true
  left join songs sg on sg.id = lm.song_id
  where auth.uid() in (k.user_a, k.user_b)
    and o.is_active
    and not is_blocked_between(k.user_a, k.user_b)
  order by coalesce(lm.sent_at, k.created_at) desc;
$$;

-- ---------------------------------------------------------------- Chat
drop function if exists public.get_messages(uuid, int);  -- por si ya existía otra versión
create function public.get_messages(p_conversation uuid, p_limit int default 200)
returns table (id uuid, sender_id uuid, body text, song_title text, song_artist text, sent_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if not can_access_conversation(p_conversation) then
    raise exception 'Esta conversación no está disponible';
  end if;
  return query
    select * from (
      select m.id, m.sender_id, m.body, sg.title, ar.name, m.sent_at
      from messages m
      left join songs sg on sg.id = m.song_id
      left join artists ar on ar.id = sg.artist_id
      where m.conversation_id = p_conversation
      order by m.sent_at desc
      limit greatest(1, least(p_limit, 500))) t
    order by t.sent_at;
end $$;

create or replace function public.send_message(
  p_conversation uuid, p_body text, p_song_title text default null, p_song_artist text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); sid bigint; mid uuid; txt text := trim(coalesce(p_body, ''));
begin
  if me is null then raise exception 'No autenticado'; end if;
  if not can_access_conversation(p_conversation) then
    raise exception 'No puedes enviar mensajes en esta conversación';
  end if;
  if p_song_title is not null then
    select s.id into sid from songs s join artists a on a.id = s.artist_id
     where s.title = p_song_title and a.name = p_song_artist and s.active limit 1;
    if sid is not null then
      insert into messages (conversation_id, sender_id, song_id)
      values (p_conversation, me, sid) returning id into mid;
    else  -- canción fuera del catálogo: se manda como texto
      insert into messages (conversation_id, sender_id, body)
      values (p_conversation, me, left('♪ ' || p_song_title || ' — ' || coalesce(p_song_artist, ''), 1000))
      returning id into mid;
    end if;
  else
    if char_length(txt) not between 1 and 1000 then
      raise exception 'El mensaje debe tener entre 1 y 1000 caracteres';
    end if;
    insert into messages (conversation_id, sender_id, body)
    values (p_conversation, me, txt) returning id into mid;
  end if;
  return mid;
end $$;

-- ---------------------------------------------------------------- Tiempo real
do $$ begin
  begin alter publication supabase_realtime add table public.messages;
  exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.connections;
  exception when duplicate_object then null; end;
end $$;

-- ---------------------------------------------------------------- Permisos
revoke all on function public.save_music_profile(text,text,text,text,text[],text[],jsonb,text[],boolean) from public, anon;
revoke all on function public.my_music_profile() from public, anon;
revoke all on function public.my_connections() from public, anon;
revoke all on function public.get_messages(uuid,int) from public, anon;
revoke all on function public.send_message(uuid,text,text,text) from public, anon;
grant execute on function public.save_music_profile(text,text,text,text,text[],text[],jsonb,text[],boolean) to authenticated;
grant execute on function public.my_music_profile() to authenticated;
grant execute on function public.my_connections() to authenticated;
grant execute on function public.get_messages(uuid,int) to authenticated;
grant execute on function public.send_message(uuid,text,text,text) to authenticated;
-- Las funciones existentes del schema que usa la app:
grant execute on function public.discover_candidates(int,int,int) to authenticated;
grant execute on function public.react(uuid, reaction_kind) to authenticated;
grant execute on function public.mark_read(uuid) to authenticated;
