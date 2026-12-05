-- =============================================================================
-- CONECTAR LA APP DE MÚSICA DE CADA PERSONA (vía Last.fm).
--
-- Ejecuta este archivo DESPUÉS de juegos_amigos.sql. Es repetible.
--
-- Cada persona conecta su cuenta de Last.fm (que recibe lo que escucha en
-- Spotify, YouTube Music, Apple Music, Deezer…). La app sincroniza aquí sus
-- canciones escuchadas y sus artistas más escuchados. Con eso:
--   * la compatibilidad compara lo que REALMENTE escuchan;
--   * "Coincidencias" muestra si un amigo escuchó lo mismo o algo parecido.
-- =============================================================================

-- De dónde vino cada escucha: 'app' (▶ dentro de Spectrum) o 'lastfm'.
alter table public.listens add column if not exists source text not null default 'app';

create table if not exists public.lastfm_links (
  user_id      uuid primary key references public.profiles(id) on delete cascade,
  username     text not null check (username ~ '^[A-Za-z0-9_.-]{2,40}$'),
  connected_at timestamptz not null default now(),
  last_sync    timestamptz
);
alter table public.lastfm_links enable row level security;
drop policy if exists lastfm_links_read on public.lastfm_links;
create policy lastfm_links_read on public.lastfm_links for select to authenticated
  using (user_id = auth.uid());

-- Artistas más escuchados (último mes) según Last.fm.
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

-- ---------------------------------------------------------------- Vínculo
create or replace function public.link_lastfm(p_username text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  insert into lastfm_links (user_id, username) values (auth.uid(), trim(p_username))
  on conflict (user_id) do update
    set username = excluded.username, connected_at = now(), last_sync = null;
end $$;

-- Desconectar: también borra lo que se había importado de Last.fm.
create or replace function public.unlink_lastfm() returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from lastfm_links where user_id = auth.uid();
  delete from listened_artists where user_id = auth.uid();
  delete from listens where user_id = auth.uid() and source = 'lastfm';
end $$;

create or replace function public.my_lastfm() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('username', username, 'last_sync', last_sync)
  from lastfm_links where user_id = auth.uid();
$$;

-- ---------------------------------------------------------------- Sincronizar

-- p_tracks: [{"title","artist","plays","last_played" (segundos epoch), "cover"}]
-- p_artists: [{"name","plays"}]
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
    raise exception 'Primero conecta tu cuenta de Last.fm';
  end if;

  for j in select value from jsonb_array_elements(coalesce(p_tracks, '[]'::jsonb)) limit 300 loop
    sid := upsert_song(j);
    continue when sid is null;
    insert into listens (user_id, song_id, plays, listened_at, source)
    values (me, sid, greatest(1, coalesce((j ->> 'plays')::int, 1)),
            coalesce(to_timestamp((j ->> 'last_played')::bigint), now()), 'lastfm')
    on conflict (user_id, song_id) do update set
      plays       = greatest(listens.plays, excluded.plays),
      listened_at = greatest(listens.listened_at, excluded.listened_at);
    n_tracks := n_tracks + 1;
  end loop;

  delete from listened_artists where user_id = me;
  for j in select value from jsonb_array_elements(coalesce(p_artists, '[]'::jsonb)) limit 50 loop
    aid := upsert_artist(j ->> 'name');
    continue when aid is null;
    insert into listened_artists (user_id, artist_id, plays)
    values (me, aid, greatest(0, coalesce((j ->> 'plays')::int, 0)))
    on conflict (user_id, artist_id) do update set plays = excluded.plays;
    n_artists := n_artists + 1;
  end loop;

  update lastfm_links set last_sync = now() where user_id = me;
  return jsonb_build_object('tracks', n_tracks, 'artists', n_artists, 'last_sync', now());
end $$;

-- ---------------------------------------------------------------- Compatibilidad
-- Ahora también cuenta lo que cada quien ESCUCHA (últimos 30 días y sus
-- artistas más escuchados), no solo sus favoritos del perfil.
create or replace function public.compat(a uuid, b uuid) returns int
language sql stable security definer set search_path = public as $$
  with sa as (
    select 'g' || genre_id k from profile_genres where user_id = a
    union select 'a' || artist_id from profile_artists where user_id = a
    union select 'a' || artist_id from listened_artists where user_id = a
    union select 's' || song_id from profile_songs where user_id = a
    union select 's' || song_id from listens
          where user_id = a and listened_at > now() - interval '30 days'),
  sb as (
    select 'g' || genre_id k from profile_genres where user_id = b
    union select 'a' || artist_id from profile_artists where user_id = b
    union select 'a' || artist_id from listened_artists where user_id = b
    union select 's' || song_id from profile_songs where user_id = b
    union select 's' || song_id from listens
          where user_id = b and listened_at > now() - interval '30 days')
  select coalesce(round(100.0 *
    (select count(*) from (select k from sa intersect select k from sb) x) /
    nullif((select count(*) from (select k from sa union select k from sb) y), 0)), 0)::int;
$$;

-- ---------------------------------------------------------------- Permisos
revoke all on function public.link_lastfm(text) from public, anon;
revoke all on function public.unlink_lastfm() from public, anon;
revoke all on function public.my_lastfm() from public, anon;
revoke all on function public.sync_lastfm(jsonb, jsonb) from public, anon;
grant execute on function public.link_lastfm(text) to authenticated;
grant execute on function public.unlink_lastfm() to authenticated;
grant execute on function public.my_lastfm() to authenticated;
grant execute on function public.sync_lastfm(jsonb, jsonb) to authenticated;
grant execute on function public.compat(uuid, uuid) to authenticated;
grant select on public.lastfm_links, public.listened_artists to authenticated;
