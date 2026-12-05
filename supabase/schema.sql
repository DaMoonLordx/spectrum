-- =============================================================================
-- SPECTRUM · Esquema de base de datos para Supabase (PostgreSQL)
-- Ejecutar completo en: Supabase → SQL Editor → New query → Run
-- Incluye: enums, tablas, seguridad por fila (RLS), funciones y datos base.
-- =============================================================================

create extension if not exists pgcrypto;

-- -----------------------------------------------------------------------------
-- 1. ENUMERACIONES (reemplazan los textos libres del modelo)
-- -----------------------------------------------------------------------------
create type user_role         as enum ('cliente', 'administrador', 'operador');
create type difficulty_level  as enum ('facil', 'media', 'dificil');
create type game_type         as enum ('trivia', 'adivina_cancion', 'completa_titulo');
create type connection_status as enum ('pendiente', 'aceptada', 'rechazada', 'desconectada');
create type reaction_kind     as enum ('me_gusta', 'descartar');
create type report_target     as enum ('perfil', 'mensaje');
create type report_status     as enum ('pendiente', 'en_revision', 'resuelto', 'descartado');
create type resolution_action as enum ('advertencia', 'retirada_contenido', 'suspension', 'sin_infraccion');
create type who_can_message   as enum ('conexiones', 'todos');
create type music_service     as enum ('spotify', 'apple_music', 'youtube_music');

-- -----------------------------------------------------------------------------
-- 2. USUARIOS Y PERFIL MUSICAL
-- -----------------------------------------------------------------------------
create table public.profiles (
  id              uuid primary key references auth.users(id) on delete cascade,
  name            text not null check (char_length(name) between 2 and 40),
  email           text not null,
  role            user_role not null default 'cliente',
  birth_date      date not null,
  is_active       boolean not null default true,
  suspended_until timestamptz,
  created_at      timestamptz not null default now()
);

-- Relación 1 a 1 con profiles; si se borra la cuenta se borra el perfil musical.
create table public.music_profiles (
  user_id     uuid primary key references public.profiles(id) on delete cascade,
  username    text not null unique check (username ~ '^[a-z0-9._]{3,20}$'),
  city        text not null default '' check (char_length(city) <= 40),
  bio         text not null default '' check (char_length(bio) <= 120),
  difficulty  difficulty_level not null default 'media',
  setup_step  int not null default 0 check (setup_step between 0 and 5),
  configured  boolean not null default false,
  -- Ubicación APROXIMADA: 1 decimal ≈ 11 km. Nunca se guarda la ubicación exacta.
  approx_lat  numeric(5,1),
  approx_lng  numeric(5,1),
  updated_at  timestamptz not null default now()
);

create table public.user_settings (
  user_id               uuid primary key references public.profiles(id) on delete cascade,
  -- Cuenta
  phone                 text not null default '',
  two_factor            boolean not null default false,
  language              text not null default 'es',
  region                text not null default 'México',
  -- Notificaciones
  n_new_connections     boolean not null default true,
  n_messages            boolean not null default true,
  n_new_likes           boolean not null default true,
  n_game_challenges     boolean not null default false,
  n_music_news          boolean not null default true,
  n_weekly_summary      boolean not null default false,
  dnd_enabled           boolean not null default true,
  dnd_from              time not null default '22:00',
  dnd_to                time not null default '07:00',
  -- Privacidad
  appear_in_discover    boolean not null default true,
  show_age              boolean not null default true,
  show_activity         boolean not null default false,
  who_can_message       who_can_message not null default 'conexiones',
  age_min               int not null default 18 check (age_min >= 18),
  age_max               int not null default 30 check (age_max <= 99),
  max_distance_km       int not null default 25 check (max_distance_km between 1 and 100),
  check (age_min < age_max)
);

create table public.consents (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references public.profiles(id) on delete cascade,
  kind        text not null check (kind in ('terminos', 'privacidad', 'servicio_musical')),
  version     text not null default '1.0',
  granted     boolean not null,
  granted_at  timestamptz not null default now()
);

-- -----------------------------------------------------------------------------
-- 3. CATÁLOGOS MUSICALES
-- -----------------------------------------------------------------------------
create table public.genres (
  id    bigint generated always as identity primary key,
  name  text not null unique
);

create table public.artists (
  id            bigint generated always as identity primary key,
  name          text not null unique,
  genre_id      bigint references public.genres(id),
  release_date  date not null default current_date,   -- "nuevo" se calcula con esta fecha
  external_id   text,
  active        boolean not null default true
);

create table public.songs (
  id            bigint generated always as identity primary key,
  title         text not null,
  artist_id     bigint not null references public.artists(id) on delete cascade,
  album         text,
  duration_sec  int check (duration_sec > 0),
  release_date  date not null default current_date,
  external_id   text,
  preview_url   text,
  active        boolean not null default true,
  unique (title, artist_id)
);

-- Colaboraciones y versiones explícitas (relaciones documentadas).
create table public.song_credits (
  song_id    bigint not null references public.songs(id) on delete cascade,
  artist_id  bigint not null references public.artists(id) on delete cascade,
  role       text not null default 'colaboracion' check (role in ('principal', 'colaboracion')),
  primary key (song_id, artist_id)
);
create table public.song_versions (
  song_id          bigint not null references public.songs(id) on delete cascade,
  original_song_id bigint not null references public.songs(id) on delete cascade,
  kind             text not null check (kind in ('version', 'remix', 'en_vivo')),
  primary key (song_id, original_song_id)
);

create table public.profile_genres  (
  user_id uuid not null references public.profiles(id) on delete cascade,
  genre_id bigint not null references public.genres(id) on delete cascade,
  primary key (user_id, genre_id)
);
create table public.profile_artists (
  user_id uuid not null references public.profiles(id) on delete cascade,
  artist_id bigint not null references public.artists(id) on delete cascade,
  primary key (user_id, artist_id)
);
create table public.profile_songs   (
  user_id uuid not null references public.profiles(id) on delete cascade,
  song_id bigint not null references public.songs(id) on delete cascade,
  primary key (user_id, song_id)
);
-- Tendencia = reproducciones/favoritos recientes (se calcula, no se guarda como marca).
create view public.song_trending as
  select s.id as song_id, count(ps.user_id) as favorites
  from public.songs s
  left join public.profile_songs ps on ps.song_id = s.id
  group by s.id;

create table public.favorite_games  (
  user_id uuid not null references public.profiles(id) on delete cascade,
  game game_type not null,
  primary key (user_id, game)
);

-- Servicio musical conectado (los tokens NO se guardan aquí: fase 2, vía Edge Function + Vault).
create table public.music_accounts (
  id               bigint generated always as identity primary key,
  user_id          uuid not null references public.profiles(id) on delete cascade,
  service          music_service not null,
  scopes           text[] not null default '{}',
  consent_at       timestamptz not null default now(),
  connected        boolean not null default true,
  unique (user_id, service)
);

-- Límites: máximo 5 géneros y 6 canciones favoritas.
create function public.limit_favorites() returns trigger language plpgsql as $$
begin
  if tg_table_name = 'profile_genres' and
     (select count(*) from public.profile_genres where user_id = new.user_id) >= 5 then
    raise exception 'Puedes elegir hasta 5 géneros';
  end if;
  if tg_table_name = 'profile_songs' and
     (select count(*) from public.profile_songs where user_id = new.user_id) >= 6 then
    raise exception 'Puedes elegir hasta 6 canciones';
  end if;
  return new;
end $$;
create trigger trg_limit_genres before insert on public.profile_genres
  for each row execute function public.limit_favorites();
create trigger trg_limit_songs before insert on public.profile_songs
  for each row execute function public.limit_favorites();

-- -----------------------------------------------------------------------------
-- 4. SOCIAL: REACCIONES, CONEXIONES, BLOQUEOS, CHAT
-- -----------------------------------------------------------------------------
create table public.reactions (               -- "me gusta" separado de la conexión
  from_user  uuid not null references public.profiles(id) on delete cascade,
  to_user    uuid not null references public.profiles(id) on delete cascade,
  kind       reaction_kind not null,
  created_at timestamptz not null default now(),
  primary key (from_user, to_user),
  check (from_user <> to_user)
);

create table public.connections (
  id           uuid primary key default gen_random_uuid(),
  user_a       uuid not null references public.profiles(id) on delete cascade,
  user_b       uuid not null references public.profiles(id) on delete cascade,
  initiated_by uuid not null references public.profiles(id) on delete cascade,
  status       connection_status not null default 'pendiente',
  created_at   timestamptz not null default now(),
  responded_at timestamptz,
  check (user_a < user_b),                    -- un solo registro por pareja
  unique (user_a, user_b)
);

create table public.blocks (
  id         bigint generated always as identity primary key,
  blocker    uuid not null references public.profiles(id) on delete cascade,
  blocked    uuid not null references public.profiles(id) on delete cascade,
  reason     text,
  active     boolean not null default true,
  created_at timestamptz not null default now(),
  unblocked_at timestamptz,
  check (blocker <> blocked),
  unique (blocker, blocked)
);

create table public.conversations (
  id            uuid primary key default gen_random_uuid(),
  connection_id uuid not null unique references public.connections(id) on delete cascade,
  closed        boolean not null default false,
  created_at    timestamptz not null default now()
);

create table public.messages (
  id              uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id       uuid not null references public.profiles(id) on delete cascade,
  body            text check (char_length(body) between 1 and 1000),
  song_id         bigint references public.songs(id),
  sent_at         timestamptz not null default now(),
  read_at         timestamptz,
  check (body is not null or song_id is not null)
);
create index on public.messages (conversation_id, sent_at);

-- -----------------------------------------------------------------------------
-- 5. JUEGOS
-- -----------------------------------------------------------------------------
create table public.trivia_questions (
  id            uuid primary key default gen_random_uuid(),
  game          game_type not null default 'trivia',
  prompt        text not null check (char_length(prompt) between 10 and 200),
  options       text[] not null check (array_length(options, 1) = 4),   -- exactamente 4
  correct_index int not null check (correct_index between 0 and 3),     -- una sola correcta
  difficulty    difficulty_level not null default 'media',
  active        boolean not null default true,
  author_id     uuid references public.profiles(id) on delete set null,
  reviewed_by   uuid references public.profiles(id) on delete set null,
  created_at    timestamptz not null default now()
);

create table public.game_matches (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles(id) on delete cascade,
  game       game_type not null,
  difficulty difficulty_level not null,
  score      int not null check (score >= 0),
  played_at  timestamptz not null default now()
);

create table public.match_answers (
  id            bigint generated always as identity primary key,
  match_id      uuid not null references public.game_matches(id) on delete cascade,
  question_id   uuid references public.trivia_questions(id) on delete set null,
  prompt        text not null,                      -- copia: sirve también para preguntas base
  chosen_index  int check (chosen_index between 0 and 3),   -- null = se acabó el tiempo
  correct       boolean not null
);

-- -----------------------------------------------------------------------------
-- 6. REPORTES Y MODERACIÓN
-- -----------------------------------------------------------------------------
create table public.reports (
  id                uuid primary key default gen_random_uuid(),
  reporter_id       uuid not null references public.profiles(id) on delete cascade,
  target_type       report_target not null,
  target_user_id    uuid not null references public.profiles(id) on delete cascade,
  target_message_id uuid references public.messages(id) on delete set null,
  title             text not null check (char_length(title) between 3 and 80),
  reason            text not null check (char_length(reason) between 10 and 500),
  status            report_status not null default 'pendiente',
  assigned_to       uuid references public.profiles(id) on delete set null,
  created_at        timestamptz not null default now(),
  reviewed_at       timestamptz,
  closed_at         timestamptz,
  check (target_type <> 'mensaje' or target_message_id is not null)
);

create table public.resolutions (
  id          bigint generated always as identity primary key,
  report_id   uuid not null unique references public.reports(id) on delete cascade,
  operator_id uuid references public.profiles(id) on delete set null,
  action      resolution_action not null,
  notes       text not null default '',
  resolved_at timestamptz not null default now()
);

create table public.audit_log (
  id         bigint generated always as identity primary key,
  actor_id   uuid references public.profiles(id) on delete set null,
  action     text not null,
  entity     text not null,
  entity_id  text,
  detail     jsonb,
  created_at timestamptz not null default now()
);

-- -----------------------------------------------------------------------------
-- 7. FUNCIONES AUXILIARES
-- -----------------------------------------------------------------------------
create function public.has_role(r user_role) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles
                 where id = auth.uid() and role = r and is_active);
$$;

create function public.is_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles
                 where id = auth.uid() and role in ('administrador', 'operador') and is_active);
$$;

create function public.is_blocked_between(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from blocks
                 where active and ((blocker = a and blocked = b) or (blocker = b and blocked = a)));
$$;

create function public.can_access_conversation(conv uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from conversations c
    join connections k on k.id = c.connection_id
    where c.id = conv and not c.closed and k.status = 'aceptada'
      and auth.uid() in (k.user_a, k.user_b)
      and not is_blocked_between(k.user_a, k.user_b));
$$;

create function public.log_audit(p_action text, p_entity text, p_id text, p_detail jsonb default null)
returns void language sql security definer set search_path = public as $$
  insert into audit_log(actor_id, action, entity, entity_id, detail)
  values (auth.uid(), p_action, p_entity, p_id, p_detail);
$$;

-- Compatibilidad 0-100: elementos favoritos en común / elementos distintos entre ambos.
create function public.compat(a uuid, b uuid) returns int
language sql stable security definer set search_path = public as $$
  with sa as (
    select 'g' || genre_id k from profile_genres where user_id = a
    union select 'a' || artist_id from profile_artists where user_id = a
    union select 's' || song_id from profile_songs where user_id = a),
  sb as (
    select 'g' || genre_id k from profile_genres where user_id = b
    union select 'a' || artist_id from profile_artists where user_id = b
    union select 's' || song_id from profile_songs where user_id = b)
  select coalesce(round(100.0 *
    (select count(*) from (select k from sa intersect select k from sb) x) /
    nullif((select count(*) from (select k from sa union select k from sb) y), 0)), 0)::int;
$$;

-- -----------------------------------------------------------------------------
-- 8. ALTA DE USUARIOS (trigger sobre auth.users)
--    El rol SIEMPRE es 'cliente'. Admin y operador los asigna un administrador.
-- -----------------------------------------------------------------------------
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  b date;
  base text;
begin
  b := nullif(new.raw_user_meta_data ->> 'birth_date', '')::date;
  if b is null or b > (current_date - interval '18 years') then
    raise exception 'Debes ser mayor de 18 años';
  end if;
  if coalesce(new.raw_user_meta_data ->> 'accepted_terms', 'false') <> 'true' then
    raise exception 'Debes aceptar los términos y el aviso de privacidad';
  end if;

  insert into profiles (id, name, email, role, birth_date)
  values (new.id,
          coalesce(nullif(trim(new.raw_user_meta_data ->> 'name'), ''), 'Usuario'),
          new.email, 'cliente', b);

  base := left(regexp_replace(lower(split_part(new.email, '@', 1)), '[^a-z0-9._]', '', 'g'), 14);
  if char_length(base) < 3 then base := 'user'; end if;
  insert into music_profiles (user_id, username)
  values (new.id, base || substr(md5(new.id::text), 1, 4));
  insert into user_settings (user_id) values (new.id);
  insert into consents (user_id, kind, granted)
  values (new.id, 'terminos', true), (new.id, 'privacidad', true);
  return new;
end $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Un usuario normal no puede cambiar su rol, estado ni fecha de nacimiento.
create function public.protect_profile() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not has_role('administrador') and
     (new.role <> old.role or new.is_active <> old.is_active or
      new.birth_date <> old.birth_date or new.suspended_until is distinct from old.suspended_until
      or new.email <> old.email) then
    raise exception 'No tienes permiso para cambiar esos datos';
  end if;
  return new;
end $$;
create trigger trg_protect_profile before update on public.profiles
  for each row execute function public.protect_profile();

-- Registro del último cambio del perfil musical.
create function public.touch_music_profile() returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;
create trigger trg_touch_mp before update on public.music_profiles
  for each row execute function public.touch_music_profile();

-- -----------------------------------------------------------------------------
-- 9. FUNCIONES DE NEGOCIO (RPC)
-- -----------------------------------------------------------------------------

-- Marca el perfil como configurado solo si están los campos requeridos.
create function public.complete_profile_setup() returns boolean
language plpgsql security definer set search_path = public as $$
declare mp music_profiles;
begin
  select * into mp from music_profiles where user_id = auth.uid();
  if mp.user_id is null then raise exception 'Perfil no encontrado'; end if;
  if char_length(trim(mp.bio)) < 10 then raise exception 'Escribe una descripción de al menos 10 caracteres'; end if;
  if not exists (select 1 from profile_genres where user_id = auth.uid()) then
    raise exception 'Elige al menos un género';
  end if;
  update music_profiles set configured = true, setup_step = 5 where user_id = auth.uid();
  return true;
end $$;

-- Personas sugeridas. Aplica privacidad (Descubrir), bloqueos, edad y distancia.
create function public.discover_candidates(p_age_min int, p_age_max int, p_max_km int)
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
         coalesce((select jsonb_agg(jsonb_build_object('title', sg.title, 'artist', ar.name))
               from songs sg join artists ar on ar.id = sg.artist_id
               join profile_songs x on x.song_id = sg.id and x.user_id = b.id
               join profile_songs y on y.song_id = sg.id and y.user_id = auth.uid()), '[]'::jsonb)
  from base b
  where (b.yrs between p_age_min and p_age_max)
    and (b.dist is null or b.dist <= p_max_km)
  order by 7 desc, b.name;
$$;

-- "Me gusta" o descartar. Si ambos se dieron "me gusta" se crea la conexión aceptada.
create function public.react(p_to uuid, p_kind reaction_kind) returns text
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); cid uuid;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if p_to = me then raise exception 'Operación no válida'; end if;
  if is_blocked_between(me, p_to) then raise exception 'Esta persona no está disponible'; end if;

  insert into reactions (from_user, to_user, kind) values (me, p_to, p_kind)
  on conflict (from_user, to_user) do update set kind = excluded.kind, created_at = now();

  if p_kind = 'me_gusta' and exists (
       select 1 from reactions where from_user = p_to and to_user = me and kind = 'me_gusta') then
    insert into connections (user_a, user_b, initiated_by, status, responded_at)
    values (least(me, p_to), greatest(me, p_to), p_to, 'aceptada', now())
    on conflict (user_a, user_b)
      do update set status = 'aceptada', responded_at = now()
    returning id into cid;
    insert into conversations (connection_id) values (cid) on conflict (connection_id) do update set closed = false;
    return 'conectados';
  end if;
  return 'registrado';
end $$;

-- Conexiones propias con último mensaje y mensajes sin leer.
create function public.my_connections()
returns table (
  connection_id uuid, other_id uuid, other_name text, other_username text,
  status connection_status, compatibility int, conversation_id uuid,
  last_body text, last_song_title text, last_at timestamptz, unread int)
language sql stable security definer set search_path = public as $$
  select k.id, o.id, o.name, mp.username, k.status, compat(auth.uid(), o.id),
         cv.id, lm.body, sg.title, lm.sent_at,
         coalesce((select count(*)::int from messages m
                   where m.conversation_id = cv.id and m.sender_id <> auth.uid() and m.read_at is null), 0)
  from connections k
  join profiles o on o.id = case when k.user_a = auth.uid() then k.user_b else k.user_a end
  join music_profiles mp on mp.user_id = o.id
  left join conversations cv on cv.connection_id = k.id
  left join lateral (select * from messages m where m.conversation_id = cv.id
                     order by m.sent_at desc limit 1) lm on true
  left join songs sg on sg.id = lm.song_id
  where auth.uid() in (k.user_a, k.user_b)
    and not is_blocked_between(k.user_a, k.user_b)
  order by coalesce(lm.sent_at, k.created_at) desc;
$$;

-- Perfil de otra persona: solo lo que permite compartir.
create function public.get_public_profile(p_user uuid)
returns table (
  user_id uuid, name text, age int, username text, city text, bio text,
  compatibility int, genres text[], artists text[], songs jsonb, connected boolean)
language sql stable security definer set search_path = public as $$
  select p.id, p.name, case when s.show_age then extract(year from age(p.birth_date))::int end,
         mp.username, mp.city, mp.bio, compat(auth.uid(), p.id),
         array(select g.name from genres g join profile_genres x on x.genre_id = g.id and x.user_id = p.id),
         array(select a.name from artists a join profile_artists x on x.artist_id = a.id and x.user_id = p.id),
         coalesce((select jsonb_agg(jsonb_build_object('title', sg.title, 'artist', ar.name))
                   from songs sg join artists ar on ar.id = sg.artist_id
                   join profile_songs x on x.song_id = sg.id and x.user_id = p.id), '[]'::jsonb),
         exists (select 1 from connections c where c.status = 'aceptada'
                 and c.user_a = least(auth.uid(), p.id) and c.user_b = greatest(auth.uid(), p.id))
  from profiles p
  join music_profiles mp on mp.user_id = p.id
  join user_settings s on s.user_id = p.id
  where p.id = p_user and p.is_active and not is_blocked_between(auth.uid(), p.id);
$$;

create function public.set_connection_status(p_connection uuid, p_status connection_status)
returns void language plpgsql security definer set search_path = public as $$
begin
  update connections set status = p_status, responded_at = now()
  where id = p_connection and auth.uid() in (user_a, user_b);
  if not found then raise exception 'Conexión no encontrada'; end if;
end $$;

create function public.mark_read(p_conversation uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not can_access_conversation(p_conversation) then return; end if;
  update messages set read_at = now()
  where conversation_id = p_conversation and sender_id <> auth.uid() and read_at is null;
end $$;

create function public.close_conversation(p_conversation uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update conversations c set closed = true
  from connections k
  where c.id = p_conversation and k.id = c.connection_id and auth.uid() in (k.user_a, k.user_b);
end $$;

create function public.block_user(p_user uuid, p_reason text default null) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_user = auth.uid() then raise exception 'Operación no válida'; end if;
  insert into blocks (blocker, blocked, reason) values (auth.uid(), p_user, p_reason)
  on conflict (blocker, blocked) do update set active = true, reason = excluded.reason,
    created_at = now(), unblocked_at = null;
end $$;

create function public.unblock_user(p_user uuid) returns void
language sql security definer set search_path = public as $$
  update blocks set active = false, unblocked_at = now()
  where blocker = auth.uid() and blocked = p_user;
$$;

-- Moderación: toma un reporte.
create function public.claim_report(p_report uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not has_role('operador') and not has_role('administrador') then
    raise exception 'Sin permiso';
  end if;
  update reports set assigned_to = auth.uid(), status = 'en_revision', reviewed_at = now()
  where id = p_report and status in ('pendiente', 'en_revision');
end $$;

-- Moderación: resuelve un reporte (con acción controlada y, si aplica, suspensión).
create function public.resolve_report(p_report uuid, p_action resolution_action, p_notes text)
returns void language plpgsql security definer set search_path = public as $$
declare r reports;
begin
  if not has_role('operador') and not has_role('administrador') then
    raise exception 'Sin permiso';
  end if;
  select * into r from reports where id = p_report;
  if r.id is null then raise exception 'Reporte no encontrado'; end if;

  insert into resolutions (report_id, operator_id, action, notes)
  values (p_report, auth.uid(), p_action, coalesce(p_notes, ''))
  on conflict (report_id) do update
    set action = excluded.action, notes = excluded.notes, resolved_at = now(), operator_id = auth.uid();

  update reports set status = case when p_action = 'sin_infraccion' then 'descartado'::report_status
                                   else 'resuelto'::report_status end,
                     closed_at = now(), reviewed_at = coalesce(reviewed_at, now()),
                     assigned_to = coalesce(assigned_to, auth.uid())
  where id = p_report;

  if p_action = 'suspension' then
    update profiles set suspended_until = now() + interval '7 days' where id = r.target_user_id;
  end if;
  perform log_audit('resolve_report', 'reports', p_report::text,
                    jsonb_build_object('action', p_action));
end $$;

-- Administración de usuarios.
create function public.admin_set_user(p_user uuid, p_active boolean, p_role user_role)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not has_role('administrador') then raise exception 'Sin permiso'; end if;
  if p_user = auth.uid() and (not p_active or p_role <> 'administrador') then
    raise exception 'No puedes desactivar ni degradar tu propia cuenta';
  end if;
  update profiles set is_active = p_active, role = p_role,
         suspended_until = case when p_active then null else suspended_until end
  where id = p_user;
  perform log_audit('admin_set_user', 'profiles', p_user::text,
                    jsonb_build_object('active', p_active, 'role', p_role));
end $$;

-- Derechos sobre los datos personales.
create function public.delete_my_account() returns void
language plpgsql security definer set search_path = public, auth as $$
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  perform log_audit('delete_account', 'profiles', auth.uid()::text);
  delete from auth.users where id = auth.uid();     -- todo lo demás cae en cascada
end $$;

create function public.export_my_data() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'perfil',        (select to_jsonb(p) - 'id' from profiles p where p.id = auth.uid()),
    'perfil_musical',(select to_jsonb(m) from music_profiles m where m.user_id = auth.uid()),
    'ajustes',       (select to_jsonb(s) from user_settings s where s.user_id = auth.uid()),
    'generos',       array(select g.name from genres g join profile_genres x on x.genre_id = g.id where x.user_id = auth.uid()),
    'artistas',      array(select a.name from artists a join profile_artists x on x.artist_id = a.id where x.user_id = auth.uid()),
    'mensajes',      coalesce((select jsonb_agg(to_jsonb(m)) from messages m where m.sender_id = auth.uid()), '[]'::jsonb),
    'partidas',      coalesce((select jsonb_agg(to_jsonb(g)) from game_matches g where g.user_id = auth.uid()), '[]'::jsonb),
    'consentimientos', coalesce((select jsonb_agg(to_jsonb(c)) from consents c where c.user_id = auth.uid()), '[]'::jsonb));
$$;

-- -----------------------------------------------------------------------------
-- 10. SEGURIDAD POR FILA (RLS)
-- -----------------------------------------------------------------------------
alter table public.profiles         enable row level security;
alter table public.music_profiles   enable row level security;
alter table public.user_settings    enable row level security;
alter table public.consents         enable row level security;
alter table public.genres           enable row level security;
alter table public.artists          enable row level security;
alter table public.songs            enable row level security;
alter table public.song_credits     enable row level security;
alter table public.song_versions    enable row level security;
alter table public.profile_genres   enable row level security;
alter table public.profile_artists  enable row level security;
alter table public.profile_songs    enable row level security;
alter table public.favorite_games   enable row level security;
alter table public.music_accounts   enable row level security;
alter table public.reactions        enable row level security;
alter table public.connections      enable row level security;
alter table public.blocks           enable row level security;
alter table public.conversations    enable row level security;
alter table public.messages         enable row level security;
alter table public.trivia_questions enable row level security;
alter table public.game_matches     enable row level security;
alter table public.match_answers    enable row level security;
alter table public.reports          enable row level security;
alter table public.resolutions      enable row level security;
alter table public.audit_log        enable row level security;

-- profiles: propio, o personal de administración/moderación.
create policy profiles_select on public.profiles for select to authenticated
  using (id = auth.uid() or is_staff());
create policy profiles_update_own on public.profiles for update to authenticated
  using (id = auth.uid() or has_role('administrador'))
  with check (id = auth.uid() or has_role('administrador'));

-- music_profiles / settings: solo la propia persona (los demás usan RPC).
create policy mp_select on public.music_profiles for select to authenticated
  using (user_id = auth.uid() or is_staff());
create policy mp_update on public.music_profiles for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy us_select on public.user_settings for select to authenticated using (user_id = auth.uid());
create policy us_update on public.user_settings for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy consents_select on public.consents for select to authenticated using (user_id = auth.uid());
create policy consents_insert on public.consents for insert to authenticated with check (user_id = auth.uid());

-- Catálogos: lectura para todos los autenticados; escritura solo administrador.
create policy genres_read  on public.genres  for select to authenticated using (true);
create policy artists_read on public.artists for select to authenticated using (active or has_role('administrador'));
create policy songs_read   on public.songs   for select to authenticated using (active or has_role('administrador'));
create policy credits_read on public.song_credits  for select to authenticated using (true);
create policy versions_read on public.song_versions for select to authenticated using (true);
create policy genres_admin  on public.genres  for all to authenticated
  using (has_role('administrador')) with check (has_role('administrador'));
create policy artists_admin on public.artists for all to authenticated
  using (has_role('administrador')) with check (has_role('administrador'));
create policy songs_admin   on public.songs   for all to authenticated
  using (has_role('administrador')) with check (has_role('administrador'));

-- Favoritos: cada persona gestiona los suyos.
create policy pg_own on public.profile_genres  for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy pa_own on public.profile_artists for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy ps_own on public.profile_songs   for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy fg_own on public.favorite_games  for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy ma_own on public.music_accounts  for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Social: las reacciones y conexiones se crean/consultan con RPC; aquí solo lectura propia.
create policy reactions_select on public.reactions for select to authenticated using (from_user = auth.uid());
create policy connections_select on public.connections for select to authenticated
  using (auth.uid() in (user_a, user_b));
create policy blocks_select on public.blocks for select to authenticated using (blocker = auth.uid());

create policy conv_select on public.conversations for select to authenticated
  using (can_access_conversation(id));
create policy msg_select on public.messages for select to authenticated
  using (can_access_conversation(conversation_id));
create policy msg_insert on public.messages for insert to authenticated
  with check (sender_id = auth.uid() and can_access_conversation(conversation_id));

-- Juegos.
create policy tq_select on public.trivia_questions for select to authenticated
  using (active or has_role('administrador'));
create policy tq_admin on public.trivia_questions for all to authenticated
  using (has_role('administrador')) with check (has_role('administrador'));
create policy gm_own_select on public.game_matches for select to authenticated using (user_id = auth.uid());
create policy gm_own_insert on public.game_matches for insert to authenticated with check (user_id = auth.uid());
create policy mans_select on public.match_answers for select to authenticated
  using (exists (select 1 from game_matches g where g.id = match_id and g.user_id = auth.uid()));
create policy mans_insert on public.match_answers for insert to authenticated
  with check (exists (select 1 from game_matches g where g.id = match_id and g.user_id = auth.uid()));

-- Reportes: cualquiera reporta; solo staff ve la cola; el reportante ve los suyos.
create policy reports_insert on public.reports for insert to authenticated
  with check (reporter_id = auth.uid() and status = 'pendiente' and reporter_id <> target_user_id);
create policy reports_select on public.reports for select to authenticated
  using (reporter_id = auth.uid() or is_staff());
create policy resolutions_select on public.resolutions for select to authenticated using (is_staff());
create policy audit_select on public.audit_log for select to authenticated
  using (has_role('administrador'));

-- Tiempo real para el chat.
alter publication supabase_realtime add table public.messages;

-- -----------------------------------------------------------------------------
-- 11. DATOS BASE
-- -----------------------------------------------------------------------------
-- El catálogo musical ya NO se inventa: géneros, artistas y canciones son
-- reales (Spotify) y se registran solos cuando alguien los guarda o los manda
-- por chat. Ejecuta después supabase/musica_real.sql.

-- Primer administrador: después de registrarte en la app, ejecuta (con tu correo):
--   update public.profiles set role = 'administrador' where email = 'tu@correo.com';


-- Eliminar usuarios (solo administrador).
create or replace function public.admin_delete_user(p_user uuid) returns void
language plpgsql security definer set search_path = public, auth as $$
begin
  if not has_role('administrador') then raise exception 'Sin permiso'; end if;
  if p_user = auth.uid() then
    raise exception 'No puedes eliminar tu propia cuenta desde aquí';
  end if;
  perform log_audit('admin_delete_user', 'profiles', p_user::text);
  delete from auth.users where id = p_user;   -- el resto cae en cascada
end $$;

revoke all on function public.admin_delete_user(uuid) from public, anon;
grant execute on function public.admin_delete_user(uuid) to authenticated;

-- -----------------------------------------------------------------------------
-- 12. SOCIAL: perfil musical, conexiones y chat (RPC)
-- -----------------------------------------------------------------------------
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
create or replace function public.get_messages(p_conversation uuid, p_limit int default 200)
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

-- -----------------------------------------------------------------------------
-- 99. PERMISOS PARA LA API (Supabase ya no los da por defecto)
-- -----------------------------------------------------------------------------
-- Uso del esquema
grant usage on schema public to authenticated;

-- Tablas: solo usuarios con sesión; RLS decide qué filas ve/cambia cada uno.
grant select, insert, update, delete on all tables in schema public to authenticated;

-- Secuencias (columnas identity) para los insert del cliente
grant usage, select on all sequences in schema public to authenticated;

-- Funciones: políticas (has_role, is_staff...) y RPC (descubrir, chat, etc.)
grant execute on all functions in schema public to authenticated;

-- Nada de esto es para visitantes sin sesión
revoke all on all tables    in schema public from anon;
revoke all on all functions in schema public from anon;

-- Para que lo que crees en el futuro también quede con permisos
alter default privileges in schema public
  grant select, insert, update, delete on tables to authenticated;
alter default privileges in schema public
  grant usage, select on sequences to authenticated;
alter default privileges in schema public
  grant execute on functions to authenticated;
