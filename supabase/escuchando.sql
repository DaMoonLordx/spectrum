-- =============================================================================
-- ESCUCHANDO AHORA + HISTORIAL (lo ven tus amigos y conexiones en tu perfil).
--
-- Ejecuta este archivo DESPUÉS de novedades.sql. Es repetible.
--
-- La música sale de Last.fm (ver LASTFM.md): la app de cada persona, mientras
-- está abierta, sube lo que suena ahora y las canciones que ya escuchó.
-- Solo amigos y conexiones aceptadas lo ven, y cada persona puede apagarlo
-- en cualquier momento (share_listening).
-- =============================================================================

-- ---------------------------------------------------------------- Privacidad
alter table public.user_settings
  add column if not exists share_listening boolean not null default true;

-- ---------------------------------------------------------------- Tablas
-- Lo que suena ahora (una fila por persona).
create table if not exists public.now_playing (
  user_id    uuid primary key references public.profiles(id) on delete cascade,
  song_id    bigint not null references public.songs(id) on delete cascade,
  started_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.now_playing enable row level security;
drop policy if exists now_playing_own on public.now_playing;
create policy now_playing_own on public.now_playing for select to authenticated
  using (user_id = auth.uid());

-- Historial: una fila por cada vez que se escuchó una canción.
create table if not exists public.listen_history (
  id        bigint generated always as identity primary key,
  user_id   uuid not null references public.profiles(id) on delete cascade,
  song_id   bigint not null references public.songs(id) on delete cascade,
  played_at timestamptz not null,
  unique (user_id, song_id, played_at)
);
create index if not exists listen_history_user_idx
  on public.listen_history (user_id, played_at desc);
alter table public.listen_history enable row level security;
drop policy if exists listen_history_own on public.listen_history;
create policy listen_history_own on public.listen_history for select to authenticated
  using (user_id = auth.uid());

-- ---------------------------------------------------------------- Subir datos
-- p_song: la canción que suena (como SharedSong.toJson) o null si no suena nada.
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
    raise exception 'Primero conecta tu cuenta de Last.fm';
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

-- p_tracks: [{"title","artist","id","artist_id","isrc","cover","played_at" (segundos epoch)}]
create or replace function public.sync_listen_history(p_tracks jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  j jsonb; sid bigint; t timestamptz; n int := 0;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from lastfm_links where user_id = me) then
    raise exception 'Primero conecta tu cuenta de Last.fm';
  end if;
  for j in select value from jsonb_array_elements(coalesce(p_tracks, '[]'::jsonb)) limit 200 loop
    t := to_timestamp((j ->> 'played_at')::bigint);
    continue when t is null or t > now() + interval '5 minutes' or t < now() - interval '90 days';
    sid := upsert_song(j);
    continue when sid is null;
    insert into listen_history (user_id, song_id, played_at) values (me, sid, t)
    on conflict do nothing;
    if found then n := n + 1; end if;
  end loop;
  delete from listen_history where user_id = me and played_at < now() - interval '90 days';
  return n;
end $$;

-- ---------------------------------------------------------------- Ver datos
-- Lo que ve quien abre el perfil de p_user: solo yo, mis amigos y mis
-- conexiones, y solo si la persona no lo apagó.
create or replace function public.listening_of(p_user uuid, p_limit int default 30)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  close_to_me boolean;
  shared boolean;
  np jsonb;
  hist jsonb;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if p_user <> me and is_blocked_between(me, p_user) then
    raise exception 'Este perfil no está disponible';
  end if;

  close_to_me := p_user = me
    or exists (select 1 from friendships f
               where f.user_a = least(me, p_user) and f.user_b = greatest(me, p_user)
                 and f.status = 'aceptada')
    or exists (select 1 from connections k
               where k.user_a = least(me, p_user) and k.user_b = greatest(me, p_user)
                 and k.status = 'aceptada');
  shared := coalesce((select s.share_listening from user_settings s where s.user_id = p_user), true);

  if not close_to_me then
    return jsonb_build_object('visible', false, 'reason', 'no_friend', 'shared', shared);
  end if;
  if p_user <> me and not shared then
    return jsonb_build_object('visible', false, 'reason', 'private', 'shared', false);
  end if;

  -- "Ahora" solo cuenta si la app avisó hace menos de 6 minutos.
  select jsonb_build_object(
           'song',    song_json(n.song_id),
           'since',   extract(epoch from n.started_at)::bigint,
           'updated', extract(epoch from n.updated_at)::bigint)
    into np
    from now_playing n
   where n.user_id = p_user and n.updated_at > now() - interval '6 minutes';

  select coalesce(jsonb_agg(jsonb_build_object(
           'song', song_json(h.song_id),
           'at',   extract(epoch from h.played_at)::bigint)
         order by h.played_at desc), '[]'::jsonb)
    into hist
    from (select lh.song_id, lh.played_at from listen_history lh
           where lh.user_id = p_user
           order by lh.played_at desc
           limit greatest(1, least(p_limit, 100))) h;

  return jsonb_build_object('visible', true, 'shared', shared, 'now', np, 'history', hist);
end $$;

-- Encender o apagar "mostrar lo que escucho". Al apagar, desaparece lo que suena.
create or replace function public.set_listening_share(p_on boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  update user_settings set share_listening = coalesce(p_on, true) where user_id = auth.uid();
  if not coalesce(p_on, true) then
    delete from now_playing where user_id = auth.uid();
  end if;
end $$;

-- Desconectar Last.fm también borra lo que suena y el historial importado.
create or replace function public.unlink_lastfm() returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from lastfm_links where user_id = auth.uid();
  delete from listened_artists where user_id = auth.uid();
  delete from listens where user_id = auth.uid() and source = 'lastfm';
  delete from now_playing where user_id = auth.uid();
  delete from listen_history where user_id = auth.uid();
end $$;

-- ---------------------------------------------------------------- Perfil ajeno
create or replace function public.person_profile(p_user uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  close_to_me boolean;
  listen_ok boolean;
  result jsonb;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if is_blocked_between(me, p_user) then raise exception 'Este perfil no está disponible'; end if;

  close_to_me := p_user = me
    or exists (select 1 from friendships f
               where f.user_a = least(me, p_user) and f.user_b = greatest(me, p_user)
                 and f.status = 'aceptada')
    or exists (select 1 from connections k
               where k.user_a = least(me, p_user) and k.user_b = greatest(me, p_user)
                 and k.status = 'aceptada');

  -- Lo que escucha solo se muestra si la persona lo permite (ajuste de privacidad).
  listen_ok := close_to_me and (p_user = me or coalesce(
    (select s2.share_listening from user_settings s2 where s2.user_id = p_user), true));

  select jsonb_build_object(
    'user_id',  p.id,
    'name',     p.name,
    'username', mp.username,
    'age',      case when s.show_age then extract(year from age(p.birth_date))::int end,
    'city',     mp.city,
    'bio',      mp.bio,
    'compatibility', compat(me, p.id),
    'genres',  to_jsonb(array(select g.name from genres g
                 join profile_genres x on x.genre_id = g.id and x.user_id = p.id)),
    'artists', to_jsonb(array(select a.name from artists a
                 join profile_artists x on x.artist_id = a.id and x.user_id = p.id)),
    'songs',   coalesce((select jsonb_agg(song_json(x.song_id))
                 from profile_songs x where x.user_id = p.id), '[]'::jsonb),
    'top_artists', case when listen_ok then to_jsonb(array(
                 select a.name from listened_artists la join artists a on a.id = la.artist_id
                 where la.user_id = p.id order by la.plays desc limit 10)) else '[]'::jsonb end,
    'recent', case when listen_ok then coalesce((
                 select jsonb_agg(song_json(t.song_id) || jsonb_build_object('plays', t.plays)
                                  order by t.listened_at desc)
                 from (select l.song_id, l.plays, l.listened_at from listens l
                       where l.user_id = p.id and l.listened_at > now() - interval '30 days'
                       order by l.listened_at desc limit 15) t), '[]'::jsonb)
               else '[]'::jsonb end,
    'can_see_listening', listen_ok,
    'listening_private', (close_to_me and not listen_ok),
    'season_points', coalesce((select sum(g.score) from game_matches g
                       where g.user_id = p.id and g.season = current_season()), 0),
    'total_points',  coalesce((select sum(g.score) from game_matches g where g.user_id = p.id), 0),
    'frame', equipped_value(w.equipped_frame),
    'badge', equipped_value(w.equipped_badge),
    'friend_status', coalesce((
        select case when f.status = 'aceptada' then 'amigo'
                    when f.requested_by = me then 'enviada' else 'recibida' end
        from friendships f
        where f.user_a = least(me, p_user) and f.user_b = greatest(me, p_user)), 'ninguno'),
    'connected', exists (select 1 from connections k
                 where k.user_a = least(me, p_user) and k.user_b = greatest(me, p_user)
                   and k.status = 'aceptada'),
    'is_me', p.id = me)
  into result
  from profiles p
  join music_profiles mp on mp.user_id = p.id
  join user_settings s on s.user_id = p.id
  left join wallets w on w.user_id = p.id
  where p.id = p_user and p.is_active;

  if result is null then raise exception 'Este perfil no está disponible'; end if;
  return result;
end $$;

-- ---------------------------------------------------------------- Permisos
revoke all on function public.set_now_playing(jsonb) from public, anon;
revoke all on function public.sync_listen_history(jsonb) from public, anon;
revoke all on function public.listening_of(uuid, int) from public, anon;
revoke all on function public.set_listening_share(boolean) from public, anon;
grant execute on function public.set_now_playing(jsonb) to authenticated;
grant execute on function public.sync_listen_history(jsonb) to authenticated;
grant execute on function public.listening_of(uuid, int) to authenticated;
grant execute on function public.set_listening_share(boolean) to authenticated;
grant execute on function public.unlink_lastfm() to authenticated;
grant execute on function public.person_profile(uuid) to authenticated;
grant select on public.now_playing, public.listen_history to authenticated;
