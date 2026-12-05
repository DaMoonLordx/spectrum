-- =============================================================================
-- AMIGOS, PUNTOS, TEMPORADAS DE 12 HORAS, MONEDAS, TIENDA Y COINCIDENCIAS.
--
-- Ejecuta este archivo UNA vez en el SQL Editor de Supabase, DESPUÉS de
-- schema.sql, fix_grants.sql, social.sql y musica_real.sql. Es repetible.
--
-- Reglas del juego:
--   * Cada partida suma sus puntos al total (rango) y a la temporada actual.
--   * Una temporada dura 12 horas: de 00:00 a 12:00 y de 12:00 a 24:00
--     (hora del centro de México).
--   * Al terminar la temporada se compara a cada persona con sus AMIGOS:
--       1.er lugar 100 monedas · 2.º 60 · 3.º 30 · por jugar 10.
--     (Si ninguno de tus amigos jugó esa temporada, recibes las 10 de
--     participación.)
--   * Las monedas se canjean en la Tienda por marcos e insignias.
-- =============================================================================

-- ---------------------------------------------------------------- Temporadas
-- Número de temporada (cuenta bloques de 12 h en hora de México).
create or replace function public.current_season() returns bigint
language sql stable as $$
  select floor(extract(epoch from (now() at time zone 'America/Mexico_City')) / 43200)::bigint;
$$;

-- Momento exacto en que termina la temporada [s].
create or replace function public.season_end(s bigint) returns timestamptz
language sql stable as $$
  select ((to_timestamp((s + 1) * 43200) at time zone 'UTC') at time zone 'America/Mexico_City');
$$;

-- ---------------------------------------------------------------- Partidas
alter table public.game_matches add column if not exists season  bigint;
alter table public.game_matches add column if not exists correct int not null default 0;
update public.game_matches
   set season = floor(extract(epoch from (played_at at time zone 'America/Mexico_City')) / 43200)::bigint
 where season is null;
alter table public.game_matches alter column season set default public.current_season();
alter table public.game_matches alter column season set not null;
do $$ begin
  alter table public.game_matches add constraint game_matches_score_max check (score <= 1500);
exception when duplicate_object then null; end $$;
create index if not exists game_matches_season_idx on public.game_matches (season, user_id);
create index if not exists game_matches_user_idx on public.game_matches (user_id);

-- Las partidas solo se guardan con submit_game_score (así nadie se pone
-- puntos de más insertando directo en la tabla).
drop policy if exists gm_own_insert on public.game_matches;

-- ---------------------------------------------------------------- Amigos
create table if not exists public.friendships (
  user_a       uuid not null references public.profiles(id) on delete cascade,
  user_b       uuid not null references public.profiles(id) on delete cascade,
  requested_by uuid not null references public.profiles(id) on delete cascade,
  status       text not null default 'pendiente' check (status in ('pendiente', 'aceptada')),
  created_at   timestamptz not null default now(),
  responded_at timestamptz,
  primary key (user_a, user_b),
  check (user_a < user_b)                       -- un solo registro por pareja
);
alter table public.friendships enable row level security;
drop policy if exists friendships_read on public.friendships;
create policy friendships_read on public.friendships for select to authenticated
  using (auth.uid() in (user_a, user_b));
-- Altas, cambios y bajas solo con las funciones de abajo.

create or replace function public.are_friends(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from friendships f
                 where f.user_a = least(a, b) and f.user_b = greatest(a, b)
                   and f.status = 'aceptada');
$$;

-- Mis amigos aceptados (ids).
create or replace function public.my_friend_ids() returns setof uuid
language sql stable security definer set search_path = public as $$
  select case when f.user_a = auth.uid() then f.user_b else f.user_a end
  from friendships f
  where auth.uid() in (f.user_a, f.user_b) and f.status = 'aceptada'
    and not is_blocked_between(f.user_a, f.user_b);
$$;

-- ---------------------------------------------------------------- Monedas y tienda
create table if not exists public.wallets (
  user_id        uuid primary key references public.profiles(id) on delete cascade,
  coins          int not null default 0 check (coins >= 0),
  equipped_frame text,
  equipped_badge text
);
alter table public.wallets enable row level security;
drop policy if exists wallets_read on public.wallets;
create policy wallets_read on public.wallets for select to authenticated
  using (user_id = auth.uid());

create table if not exists public.season_rewards (
  user_id      uuid not null references public.profiles(id) on delete cascade,
  season       bigint not null,
  position     int not null,
  participants int not null,
  points       int not null,
  coins        int not null,
  created_at   timestamptz not null default now(),
  primary key (user_id, season)
);
alter table public.season_rewards enable row level security;
drop policy if exists season_rewards_read on public.season_rewards;
create policy season_rewards_read on public.season_rewards for select to authenticated
  using (user_id = auth.uid());

create table if not exists public.reward_items (
  code        text primary key,
  kind        text not null check (kind in ('marco', 'insignia')),
  name        text not null,
  description text not null default '',
  price       int not null check (price > 0),
  value       text not null          -- color (#RRGGBB) del marco o emoji de la insignia
);
alter table public.reward_items enable row level security;
drop policy if exists reward_items_read on public.reward_items;
create policy reward_items_read on public.reward_items for select to authenticated using (true);

insert into public.reward_items (code, kind, name, description, price, value) values
  ('marco_neon',     'marco',    'Marco neón',      'Borde azul neón para tu foto',       150, '#22D3EE'),
  ('marco_rosa',     'marco',    'Marco rosa',      'Borde rosa brillante',               200, '#F472B6'),
  ('marco_oro',      'marco',    'Marco dorado',    'Para quienes siempre quedan arriba', 400, '#F59E0B'),
  ('marco_violeta',  'marco',    'Marco violeta',   'El color de Spectrum',               250, '#8B5CF6'),
  ('ins_audifonos',  'insignia', 'Melómano',        'Insignia 🎧 junto a tu nombre',      100, '🎧'),
  ('ins_microfono',  'insignia', 'Voz de karaoke',  'Insignia 🎤 junto a tu nombre',      120, '🎤'),
  ('ins_fuego',      'insignia', 'En racha',        'Insignia 🔥 junto a tu nombre',      180, '🔥'),
  ('ins_disco',      'insignia', 'Coleccionista',   'Insignia 💿 junto a tu nombre',      250, '💿'),
  ('ins_corona',     'insignia', 'Rey del ranking', 'Insignia 👑 junto a tu nombre',      500, '👑')
on conflict (code) do update set
  kind = excluded.kind, name = excluded.name, description = excluded.description,
  price = excluded.price, value = excluded.value;

create table if not exists public.user_items (
  user_id     uuid not null references public.profiles(id) on delete cascade,
  item_code   text not null references public.reward_items(code) on delete cascade,
  redeemed_at timestamptz not null default now(),
  primary key (user_id, item_code)
);
alter table public.user_items enable row level security;
drop policy if exists user_items_read on public.user_items;
create policy user_items_read on public.user_items for select to authenticated
  using (user_id = auth.uid());

-- Color del marco y emoji de la insignia que tiene puestos una persona.
create or replace function public.equipped_value(p_code text) returns text
language sql stable security definer set search_path = public as $$
  select value from reward_items where code = p_code;
$$;

-- ---------------------------------------------------------------- Escuchas
-- Canciones que cada persona escuchó en la app (▶). Sirven para
-- "Coincidencias" con amigos.
create table if not exists public.listens (
  user_id     uuid not null references public.profiles(id) on delete cascade,
  song_id     bigint not null references public.songs(id) on delete cascade,
  plays       int not null default 1,
  listened_at timestamptz not null default now(),
  primary key (user_id, song_id)
);
create index if not exists listens_song_idx on public.listens (song_id);
alter table public.listens enable row level security;
drop policy if exists listens_read on public.listens;
create policy listens_read on public.listens for select to authenticated
  using (user_id = auth.uid());

-- Artistas más escuchados (último mes) según la app de música de cada
-- persona (Last.fm). Se llena con lastfm.sql → sync_lastfm.
create table if not exists public.listened_artists (
  user_id   uuid not null references public.profiles(id) on delete cascade,
  artist_id bigint not null references public.artists(id) on delete cascade,
  plays     int not null default 0,
  primary key (user_id, artist_id)
);
alter table public.listened_artists enable row level security;
drop policy if exists listened_artists_read on public.listened_artists;
create policy listened_artists_read on public.listened_artists for select to authenticated
  using (user_id = auth.uid());

-- =============================================================================
-- FUNCIONES QUE USA LA APP
-- =============================================================================

-- ---------------------------------------------------------------- Partidas
-- Guarda una partida terminada y devuelve los puntos actualizados.
create or replace function public.submit_game_score(
  p_game text, p_points int, p_correct int, p_difficulty text default 'media')
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); last_at timestamptz;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if p_points is null or p_points < 0 or p_points > 1500 then
    raise exception 'Puntaje no válido';
  end if;
  select max(played_at) into last_at from game_matches where user_id = me;
  if last_at is not null and last_at > now() - interval '20 seconds' then
    raise exception 'Espera unos segundos antes de guardar otra partida';
  end if;
  insert into game_matches (user_id, game, difficulty, score, correct, season)
  values (me, p_game::game_type,
          coalesce(nullif(p_difficulty, ''), 'media')::difficulty_level,
          p_points, greatest(0, least(coalesce(p_correct, 0), 20)), current_season());
  return game_status();
end $$;

-- Puntos, monedas, temporada y lo que tienes puesto.
create or replace function public.game_status() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'season',         current_season(),
    'season_ends_at', season_end(current_season()),
    'season_points',  coalesce((select sum(score) from game_matches
                                where user_id = auth.uid() and season = current_season()), 0),
    'total_points',   coalesce((select sum(score) from game_matches where user_id = auth.uid()), 0),
    'games_played',   (select count(*) from game_matches where user_id = auth.uid()),
    'coins',          coalesce(w.coins, 0),
    'frame',          equipped_value(w.equipped_frame),
    'badge',          equipped_value(w.equipped_badge))
  from (select 1) x
  left join wallets w on w.user_id = auth.uid();
$$;

-- Entrega las recompensas de las temporadas que ya terminaron (las últimas
-- 2 semanas). Se llama al abrir Juegos; nunca paga dos veces la misma.
create or replace function public.claim_season_rewards() returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  s bigint;
  mine int;
  pos int;
  n int;
  pay int;
  won jsonb := '[]'::jsonb;
begin
  if me is null then raise exception 'No autenticado'; end if;
  for s in
    select distinct g.season from game_matches g
    where g.user_id = me and g.season < current_season()
      and g.season >= current_season() - 28
      and not exists (select 1 from season_rewards r where r.user_id = me and r.season = g.season)
    order by g.season
  loop
    select sum(score) into mine from game_matches where user_id = me and season = s;
    -- Yo + mis amigos que jugaron esa temporada.
    with circle as (
      select me as uid union select * from my_friend_ids()),
    totals as (
      select g.user_id, sum(g.score) pts from game_matches g
      join circle c on c.uid = g.user_id
      where g.season = s group by g.user_id)
    select 1 + count(*) filter (where pts > mine), count(*) into pos, n from totals;

    pay := case when n < 2 then 10
                when pos = 1 then 100
                when pos = 2 then 60
                when pos = 3 then 30
                else 10 end;
    insert into season_rewards (user_id, season, position, participants, points, coins)
    values (me, s, pos, n, mine, pay);
    insert into wallets (user_id, coins) values (me, pay)
    on conflict (user_id) do update set coins = wallets.coins + excluded.coins;
    won := won || jsonb_build_object('season', s, 'ended_at', season_end(s),
                                     'position', pos, 'participants', n,
                                     'points', mine, 'coins', pay);
  end loop;
  return won;
end $$;

-- Ranking de la temporada actual: 'amigos' (yo + amigos) o 'conexiones'
-- (yo + personas con conexión mutua).
create or replace function public.leaderboard(p_scope text default 'amigos')
returns table (user_id uuid, name text, username text, season_points int,
               total_points int, frame text, badge text, is_me boolean, rank_position int)
language sql stable security definer set search_path = public as $$
  with people as (
    select auth.uid() as uid
    union
    select * from my_friend_ids() where p_scope = 'amigos'
    union
    select case when k.user_a = auth.uid() then k.user_b else k.user_a end
    from connections k
    where p_scope = 'conexiones' and k.status = 'aceptada'
      and auth.uid() in (k.user_a, k.user_b)
      and not is_blocked_between(k.user_a, k.user_b)),
  rows as (
    select p.id, p.name, mp.username,
           coalesce((select sum(g.score) from game_matches g
                     where g.user_id = p.id and g.season = current_season()), 0)::int sp,
           coalesce((select sum(g.score) from game_matches g where g.user_id = p.id), 0)::int tp,
           equipped_value(w.equipped_frame) fr, equipped_value(w.equipped_badge) bd
    from people x
    join profiles p on p.id = x.uid and p.is_active
    join music_profiles mp on mp.user_id = p.id
    left join wallets w on w.user_id = p.id)
  select r.id, r.name, r.username, r.sp, r.tp, r.fr, r.bd, r.id = auth.uid(),
         (rank() over (order by r.sp desc))::int
  from rows r
  order by r.sp desc, r.tp desc, r.name;
$$;

-- ---------------------------------------------------------------- Amigos
-- Buscar personas por @usuario o nombre para agregarlas.
create or replace function public.search_people(p_query text)
returns table (user_id uuid, name text, username text, status text)
language sql stable security definer set search_path = public as $$
  select p.id, p.name, mp.username,
         case when f.status = 'aceptada' then 'amigo'
              when f.status = 'pendiente' and f.requested_by = auth.uid() then 'enviada'
              when f.status = 'pendiente' then 'recibida'
              else 'ninguno' end
  from profiles p
  join music_profiles mp on mp.user_id = p.id
  left join friendships f on f.user_a = least(auth.uid(), p.id)
                          and f.user_b = greatest(auth.uid(), p.id)
  where char_length(trim(coalesce(p_query, ''))) >= 2
    and p.id <> auth.uid() and p.role = 'cliente' and p.is_active
    and not is_blocked_between(auth.uid(), p.id)
    and (mp.username ilike '%' || ltrim(trim(p_query), '@') || '%'
         or p.name ilike '%' || trim(p_query) || '%')
  order by (mp.username = ltrim(trim(lower(p_query)), '@')) desc, p.name
  limit 20;
$$;

-- Enviar solicitud. Si la otra persona ya te había enviado una, quedan
-- como amigos. Devuelve 'amigos' o 'enviada'.
create or replace function public.send_friend_request(p_user uuid) returns text
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); f friendships;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if p_user = me then raise exception 'No puedes agregarte a ti'; end if;
  if is_blocked_between(me, p_user) then raise exception 'Esta persona no está disponible'; end if;
  if not exists (select 1 from profiles where id = p_user and role = 'cliente' and is_active) then
    raise exception 'Esta persona no está disponible';
  end if;
  select * into f from friendships where user_a = least(me, p_user) and user_b = greatest(me, p_user);
  if f.user_a is not null then
    if f.status = 'aceptada' then return 'amigos'; end if;
    if f.requested_by <> me then
      update friendships set status = 'aceptada', responded_at = now()
       where user_a = f.user_a and user_b = f.user_b;
      return 'amigos';
    end if;
    return 'enviada';
  end if;
  insert into friendships (user_a, user_b, requested_by)
  values (least(me, p_user), greatest(me, p_user), me);
  return 'enviada';
end $$;

-- Aceptar o rechazar una solicitud recibida.
create or replace function public.respond_friend_request(p_user uuid, p_accept boolean)
returns void language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'No autenticado'; end if;
  if p_accept then
    update friendships set status = 'aceptada', responded_at = now()
     where user_a = least(me, p_user) and user_b = greatest(me, p_user)
       and status = 'pendiente' and requested_by = p_user;
  else
    delete from friendships
     where user_a = least(me, p_user) and user_b = greatest(me, p_user)
       and status = 'pendiente' and requested_by = p_user;
  end if;
end $$;

-- Quitar a un amigo o cancelar una solicitud enviada.
create or replace function public.remove_friend(p_user uuid) returns void
language sql security definer set search_path = public as $$
  delete from friendships
   where user_a = least(auth.uid(), p_user) and user_b = greatest(auth.uid(), p_user);
$$;

-- Amigos + solicitudes, con sus puntos.
create or replace function public.my_friends()
returns table (user_id uuid, name text, username text, status text,
               season_points int, total_points int, frame text, badge text)
language sql stable security definer set search_path = public as $$
  select o.id, o.name, mp.username,
         case when f.status = 'aceptada' then 'amigo'
              when f.requested_by = auth.uid() then 'enviada'
              else 'recibida' end,
         coalesce((select sum(g.score) from game_matches g
                   where g.user_id = o.id and g.season = current_season()), 0)::int,
         coalesce((select sum(g.score) from game_matches g where g.user_id = o.id), 0)::int,
         equipped_value(w.equipped_frame), equipped_value(w.equipped_badge)
  from friendships f
  join profiles o on o.id = case when f.user_a = auth.uid() then f.user_b else f.user_a end
  join music_profiles mp on mp.user_id = o.id
  left join wallets w on w.user_id = o.id
  where auth.uid() in (f.user_a, f.user_b) and o.is_active
    and not is_blocked_between(f.user_a, f.user_b)
  order by (f.status = 'aceptada'), o.name;
$$;

-- ---------------------------------------------------------------- Tienda
create or replace function public.shop_items()
returns table (code text, kind text, name text, description text, price int,
               value text, owned boolean, equipped boolean)
language sql stable security definer set search_path = public as $$
  select i.code, i.kind, i.name, i.description, i.price, i.value,
         exists (select 1 from user_items u where u.user_id = auth.uid() and u.item_code = i.code),
         i.code in (select w.equipped_frame from wallets w where w.user_id = auth.uid()
                    union select w.equipped_badge from wallets w where w.user_id = auth.uid())
  from reward_items i
  order by i.kind, i.price;
$$;

-- Canjear monedas por un artículo (se equipa solo).
create or replace function public.redeem_item(p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); it reward_items; left_coins int;
begin
  if me is null then raise exception 'No autenticado'; end if;
  select * into it from reward_items where code = p_code;
  if it.code is null then raise exception 'Ese artículo no existe'; end if;
  if exists (select 1 from user_items where user_id = me and item_code = p_code) then
    raise exception 'Ya tienes este artículo';
  end if;
  update wallets set coins = coins - it.price
   where user_id = me and coins >= it.price
  returning coins into left_coins;
  if left_coins is null then raise exception 'No te alcanzan las monedas'; end if;
  insert into user_items (user_id, item_code) values (me, p_code);
  perform equip_item(p_code);
  return game_status();
end $$;

-- Ponerse (o quitarse, si ya lo traía puesto) un artículo comprado.
create or replace function public.equip_item(p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); it reward_items;
begin
  if me is null then raise exception 'No autenticado'; end if;
  select * into it from reward_items where code = p_code;
  if it.code is null or not exists (select 1 from user_items where user_id = me and item_code = p_code) then
    raise exception 'Primero canjea este artículo';
  end if;
  insert into wallets (user_id) values (me) on conflict (user_id) do nothing;
  if it.kind = 'marco' then
    update wallets set equipped_frame = case when equipped_frame = p_code then null else p_code end
     where user_id = me;
  else
    update wallets set equipped_badge = case when equipped_badge = p_code then null else p_code end
     where user_id = me;
  end if;
  return game_status();
end $$;

-- ---------------------------------------------------------------- Coincidencias
-- Registrar que escuché una canción (botón ▶).
create or replace function public.record_listen(p_song jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); sid bigint;
begin
  if me is null then return; end if;
  sid := upsert_song(p_song);
  if sid is null then return; end if;
  insert into listens (user_id, song_id) values (me, sid)
  on conflict (user_id, song_id) do update
    set plays = listens.plays + 1, listened_at = now();
end $$;

-- Lo que coincide con mis amigos: misma canción (escuchada o favorita) o
-- mismo artista (de sus canciones, favoritos o más escuchados en Last.fm).
-- kind = 'cancion' | 'artista'.
create or replace function public.friend_coincidences()
returns table (kind text, song jsonb, artist text, friend_id uuid, friend_name text,
               friend_username text, friend_song jsonb, last_at timestamptz)
language sql stable security definer set search_path = public as $$
  with friends as (select * from my_friend_ids() as fid),
  songs_of as (
    select l.user_id, l.song_id, l.listened_at as at from listens l
     where l.listened_at > now() - interval '30 days'
    union all
    select ps.user_id, ps.song_id, null::timestamptz from profile_songs ps),
  mine as (select song_id, max(at) at from songs_of where user_id = auth.uid() group by song_id),
  theirs as (
    select s.user_id, s.song_id, max(s.at) at from songs_of s
    join friends f on f.fid = s.user_id group by s.user_id, s.song_id),
  same_song as (
    select 'cancion'::text kind, song_json(t.song_id) song, ar.name artist,
           t.user_id fid, null::jsonb fsong, t.at
    from theirs t join mine m on m.song_id = t.song_id
    join songs sg on sg.id = t.song_id join artists ar on ar.id = sg.artist_id),
  artists_of as (
    select s.user_id, sg.artist_id, s.song_id, s.at from songs_of s join songs sg on sg.id = s.song_id
    union all
    select pa.user_id, pa.artist_id, null::bigint, null::timestamptz from profile_artists pa
    union all
    select la.user_id, la.artist_id, null::bigint, null::timestamptz from listened_artists la),
  my_artists as (select distinct artist_id from artists_of where user_id = auth.uid()),
  same_artist as (
    select distinct on (a.user_id, a.artist_id)
           'artista'::text kind, null::jsonb song, ar.name artist, a.user_id fid,
           case when a.song_id is null then null else song_json(a.song_id) end fsong, a.at
    from artists_of a
    join friends f on f.fid = a.user_id
    join my_artists ma on ma.artist_id = a.artist_id
    join artists ar on ar.id = a.artist_id
    where not exists (select 1 from same_song ss where ss.fid = a.user_id and ss.artist = ar.name)
    order by a.user_id, a.artist_id, a.song_id is null, a.at desc nulls last)
  select x.kind, x.song, x.artist, p.id, p.name, mp.username, x.fsong, x.at
  from (select * from same_song union all select * from same_artist) x
  join profiles p on p.id = x.fid and p.is_active
  join music_profiles mp on mp.user_id = p.id
  order by x.kind desc, x.at desc nulls last, x.artist;
$$;

-- ---------------------------------------------------------------- Permisos
revoke all on function public.my_friend_ids() from public, anon;
revoke all on function public.are_friends(uuid, uuid) from public, anon;
revoke all on function public.equipped_value(text) from public, anon;
revoke all on function public.submit_game_score(text, int, int, text) from public, anon;
revoke all on function public.game_status() from public, anon;
revoke all on function public.claim_season_rewards() from public, anon;
revoke all on function public.leaderboard(text) from public, anon;
revoke all on function public.search_people(text) from public, anon;
revoke all on function public.send_friend_request(uuid) from public, anon;
revoke all on function public.respond_friend_request(uuid, boolean) from public, anon;
revoke all on function public.remove_friend(uuid) from public, anon;
revoke all on function public.my_friends() from public, anon;
revoke all on function public.shop_items() from public, anon;
revoke all on function public.redeem_item(text) from public, anon;
revoke all on function public.equip_item(text) from public, anon;
revoke all on function public.record_listen(jsonb) from public, anon;
revoke all on function public.friend_coincidences() from public, anon;

grant execute on function public.current_season() to authenticated;
grant execute on function public.season_end(bigint) to authenticated;
grant execute on function public.my_friend_ids() to authenticated;
grant execute on function public.are_friends(uuid, uuid) to authenticated;
grant execute on function public.equipped_value(text) to authenticated;
grant execute on function public.submit_game_score(text, int, int, text) to authenticated;
grant execute on function public.game_status() to authenticated;
grant execute on function public.claim_season_rewards() to authenticated;
grant execute on function public.leaderboard(text) to authenticated;
grant execute on function public.search_people(text) to authenticated;
grant execute on function public.send_friend_request(uuid) to authenticated;
grant execute on function public.respond_friend_request(uuid, boolean) to authenticated;
grant execute on function public.remove_friend(uuid) to authenticated;
grant execute on function public.my_friends() to authenticated;
grant execute on function public.shop_items() to authenticated;
grant execute on function public.redeem_item(text) to authenticated;
grant execute on function public.equip_item(text) to authenticated;
grant execute on function public.record_listen(jsonb) to authenticated;
grant execute on function public.friend_coincidences() to authenticated;

grant select on public.friendships, public.wallets, public.season_rewards,
                public.reward_items, public.user_items, public.listens to authenticated;
