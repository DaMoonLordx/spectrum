-- =============================================================================
-- MÚSICA REAL (Spotify): canciones, artistas y géneros reales.
--
-- Ejecuta este archivo UNA vez en el SQL Editor de Supabase, DESPUÉS de
-- schema.sql, fix_grants.sql y social.sql. Es repetible (puedes volver a
-- correrlo sin problema).
--
-- Qué hace:
--   1. Borra el catálogo inventado que traía schema.sql (Luna Eléctrica...).
--   2. El catálogo se llena solo: cuando alguien guarda una canción favorita
--      o la manda por chat, se registra con su id de Spotify, su ISRC y su
--      portada.
--   3. La compatibilidad (compat) compara esas canciones, artistas y géneros
--      reales entre personas.
-- =============================================================================

alter table public.songs   add column if not exists cover_url   text;
alter table public.artists add column if not exists picture_url text;
alter table public.songs   add column if not exists isrc        text;
create index if not exists songs_external_id_idx on public.songs (external_id);

-- ---------------------------------------------------------------- 1. Limpieza
-- Mensajes que mandaban una canción inventada: se quedan como texto.
update public.messages m
   set body = left('♪ ' || s.title || ' — ' || a.name, 1000), song_id = null
  from public.songs s join public.artists a on a.id = s.artist_id
 where m.song_id = s.id
   and a.name in ('Luna Eléctrica', 'Neón Sur', 'Marea Alta', 'Aurora Vox',
                  'Cobre y Sal', 'Jazz de Barrio');

delete from public.artists   -- sus canciones y favoritos se borran en cascada
 where name in ('Luna Eléctrica', 'Neón Sur', 'Marea Alta', 'Aurora Vox',
                'Cobre y Sal', 'Jazz de Barrio');

-- Los géneros base (Pop, Rock, Indie, Jazz...) son géneros reales de Spotify:
-- se conservan.

-- ---------------------------------------------------------------- 2. Catálogo
-- Registra (o reutiliza) un artista real por su nombre. Uso interno.
create or replace function public.upsert_artist(
  p_name text, p_external text default null, p_picture text default null)
returns bigint language plpgsql security definer set search_path = public as $$
declare
  aid bigint;
  n   text := left(trim(coalesce(p_name, '')), 200);
  ext text := case when p_external ~ '^[A-Za-z0-9]{1,40}$' then p_external end;
  pic text := case when p_picture like 'https://%' and char_length(p_picture) < 500
                   then p_picture end;
begin
  if n = '' then return null; end if;
  insert into artists (name, external_id, picture_url)
  values (n, ext, pic)
  on conflict (name) do update set
    external_id = coalesce(excluded.external_id, artists.external_id),
    picture_url = coalesce(excluded.picture_url, artists.picture_url)
  returning id into aid;
  return aid;
end $$;

-- Registra (o reutiliza) una canción real. Recibe el JSON que manda la app:
-- {"title", "artist", "id" (Spotify), "artist_id" (Spotify), "isrc", "cover"}.
-- Dos canciones con el mismo título y artista cuentan como la misma
-- (así coinciden la versión single y la del álbum). Uso interno.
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
  insert into songs (title, artist_id, external_id, isrc, cover_url)
  values (t, aid, ext, code, cover)
  on conflict (title, artist_id) do update set
    external_id = coalesce(excluded.external_id, songs.external_id),
    isrc        = coalesce(excluded.isrc, songs.isrc),
    cover_url   = coalesce(excluded.cover_url, songs.cover_url)
  returning id into sid;
  return sid;
end $$;

-- JSON de una canción para la app.
create or replace function public.song_json(p_song bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('title', s.title, 'artist', a.name,
                            'id', s.external_id, 'artist_id', a.external_id,
                            'isrc', s.isrc, 'cover', s.cover_url)
  from songs s join artists a on a.id = s.artist_id where s.id = p_song;
$$;

-- ---------------------------------------------------------------- 3. Perfil
create or replace function public.save_music_profile(
  p_username text, p_city text, p_bio text, p_difficulty text,
  p_genres text[], p_artists text[], p_songs jsonb, p_games text[],
  p_complete boolean default false)
returns void language plpgsql security definer set search_path = public as $$
declare
  me  uuid := auth.uid();
  v   text;
  j   jsonb;
  aid bigint;
  sid bigint;
begin
  if me is null then raise exception 'No autenticado'; end if;

  update music_profiles set
    username   = coalesce(nullif(trim(p_username), ''), username),
    city       = trim(coalesce(p_city, '')),
    bio        = trim(coalesce(p_bio, '')),
    difficulty = coalesce(nullif(p_difficulty, ''), 'media')::difficulty_level
  where user_id = me;

  -- Géneros (los nombres de la lista de la app; se registran si no existían).
  delete from profile_genres where user_id = me;
  foreach v in array coalesce(p_genres, '{}') loop
    v := left(trim(v), 60);
    continue when v = '';
    insert into genres (name) values (v) on conflict (name) do nothing;
    insert into profile_genres (user_id, genre_id)
      select me, g.id from genres g where g.name = v
      on conflict do nothing;
  end loop;

  -- Artistas reales.
  delete from profile_artists where user_id = me;
  foreach v in array coalesce(p_artists, '{}') loop
    aid := upsert_artist(v);
    continue when aid is null;
    insert into profile_artists (user_id, artist_id)
      select me, a.id from artists a where a.id = aid and a.active
      on conflict do nothing;
  end loop;

  -- Canciones reales.
  delete from profile_songs where user_id = me;
  for j in select value from jsonb_array_elements(coalesce(p_songs, '[]'::jsonb)) loop
    sid := upsert_song(j);
    continue when sid is null;
    insert into profile_songs (user_id, song_id)
      select me, s.id from songs s where s.id = sid and s.active
      on conflict do nothing;
  end loop;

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
    'songs',   coalesce((select jsonb_agg(song_json(x.song_id))
                 from profile_songs x where x.user_id = mp.user_id), '[]'::jsonb),
    'games',   to_jsonb(array(select f.game::text from favorite_games f where f.user_id = mp.user_id)))
  from music_profiles mp where mp.user_id = auth.uid();
$$;

-- ---------------------------------------------------------------- 4. Descubrir
-- Igual que en schema.sql, pero las canciones en común traen id y portada.
create or replace function public.discover_candidates(p_age_min int, p_age_max int, p_max_km int)
returns table (
  user_id uuid, name text, age int, username text, city text, bio text,
  compatibility int, distance_km int,
  shared_genres text[], shared_artists text[], shared_songs jsonb)
language sql stable security definer set search_path = public as $$
  with me as (
    select mp.approx_lat lat, mp.approx_lng lng
    from music_profiles mp where mp.user_id = auth.uid()),
  base as (
    select p.id, p.name, extract(year from age(p.birth_date))::int as yrs,
           s.show_age, mp.username, mp.city, mp.bio,
      case when me.lat is null or mp.approx_lat is null then null
           else 6371 * 2 * asin(sqrt(
             power(sin(radians(mp.approx_lat - me.lat) / 2), 2) +
             cos(radians(me.lat)) * cos(radians(mp.approx_lat)) *
             power(sin(radians(mp.approx_lng - me.lng) / 2), 2))) end as dist
    from profiles p
    join music_profiles mp on mp.user_id = p.id
    join user_settings s on s.user_id = p.id
    cross join me
    where p.id <> auth.uid() and p.role = 'cliente' and p.is_active
      and (p.suspended_until is null or p.suspended_until < now())
      and mp.configured and s.appear_in_discover
      and not exists (select 1 from reactions r where r.from_user = auth.uid() and r.to_user = p.id)
      and not is_blocked_between(auth.uid(), p.id)
      and not exists (select 1 from connections c
                      where c.status in ('pendiente', 'aceptada')
                        and c.user_a = least(auth.uid(), p.id) and c.user_b = greatest(auth.uid(), p.id)))
  select b.id, b.name, case when b.show_age then b.yrs end, b.username, b.city, b.bio,
         compat(auth.uid(), b.id),
         case when b.dist is null then null else greatest(5, (round(b.dist / 5) * 5)::int) end,
         array(select g.name from genres g
               join profile_genres x on x.genre_id = g.id and x.user_id = b.id
               join profile_genres y on y.genre_id = g.id and y.user_id = auth.uid()),
         array(select a.name from artists a
               join profile_artists x on x.artist_id = a.id and x.user_id = b.id
               join profile_artists y on y.artist_id = a.id and y.user_id = auth.uid()),
         coalesce((select jsonb_agg(song_json(x.song_id))
               from profile_songs x
               join profile_songs y on y.song_id = x.song_id and y.user_id = auth.uid()
               where x.user_id = b.id), '[]'::jsonb)
  from base b
  where (b.yrs between p_age_min and p_age_max)
    and (b.dist is null or b.dist <= p_max_km)
  order by 7 desc, b.name;
$$;

-- Perfil público con canciones reales.
create or replace function public.get_public_profile(p_user uuid)
returns table (
  user_id uuid, name text, age int, username text, city text, bio text,
  compatibility int, genres text[], artists text[], songs jsonb, connected boolean)
language sql stable security definer set search_path = public as $$
  select p.id, p.name, case when s.show_age then extract(year from age(p.birth_date))::int end,
         mp.username, mp.city, mp.bio, compat(auth.uid(), p.id),
         array(select g.name from genres g join profile_genres x on x.genre_id = g.id and x.user_id = p.id),
         array(select a.name from artists a join profile_artists x on x.artist_id = a.id and x.user_id = p.id),
         coalesce((select jsonb_agg(song_json(x.song_id))
                   from profile_songs x where x.user_id = p.id), '[]'::jsonb),
         exists (select 1 from connections c where c.status = 'aceptada'
                 and c.user_a = least(auth.uid(), p.id) and c.user_b = greatest(auth.uid(), p.id))
  from profiles p
  join music_profiles mp on mp.user_id = p.id
  join user_settings s on s.user_id = p.id
  where p.id = p_user and p.is_active and not is_blocked_between(auth.uid(), p.id);
$$;

-- ---------------------------------------------------------------- 5. Chat
-- Mensajes con la canción real (id de Spotify, ISRC para el audio y portada).
drop function if exists public.get_messages(uuid, int);
create function public.get_messages(p_conversation uuid, p_limit int default 200)
returns table (id uuid, sender_id uuid, body text, song_title text, song_artist text,
               song_external_id text, song_isrc text, song_cover text, sent_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if not can_access_conversation(p_conversation) then
    raise exception 'Esta conversación no está disponible';
  end if;
  return query
    select * from (
      select m.id, m.sender_id, m.body, sg.title, ar.name, sg.external_id, sg.isrc, sg.cover_url, m.sent_at
      from messages m
      left join songs sg on sg.id = m.song_id
      left join artists ar on ar.id = sg.artist_id
      where m.conversation_id = p_conversation
      order by m.sent_at desc
      limit greatest(1, least(p_limit, 500))) t
    order by t.sent_at;
end $$;

-- Enviar una canción real por chat (se registra en el catálogo si hace falta).
create or replace function public.send_song(p_conversation uuid, p_song jsonb)
returns uuid language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); sid bigint; mid uuid;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if not can_access_conversation(p_conversation) then
    raise exception 'No puedes enviar mensajes en esta conversación';
  end if;
  sid := upsert_song(p_song);
  if sid is null then raise exception 'Canción no válida'; end if;
  insert into messages (conversation_id, sender_id, song_id)
  values (p_conversation, me, sid) returning id into mid;
  return mid;
end $$;

-- ---------------------------------------------------------------- Permisos
revoke all on function public.upsert_artist(text, text, text) from public, anon, authenticated;
revoke all on function public.upsert_song(jsonb) from public, anon, authenticated;
revoke all on function public.song_json(bigint) from public, anon;
revoke all on function public.get_messages(uuid, int) from public, anon;
revoke all on function public.send_song(uuid, jsonb) from public, anon;
grant execute on function public.song_json(bigint) to authenticated;
grant execute on function public.save_music_profile(text,text,text,text,text[],text[],jsonb,text[],boolean) to authenticated;
grant execute on function public.my_music_profile() to authenticated;
grant execute on function public.discover_candidates(int,int,int) to authenticated;
grant execute on function public.get_public_profile(uuid) to authenticated;
grant execute on function public.get_messages(uuid, int) to authenticated;
grant execute on function public.send_song(uuid, jsonb) to authenticated;
