-- =============================================================================
-- NOVEDADES: más modos de juego, perfil de amigos/conexiones y notificaciones.
--
-- Ejecuta este archivo DESPUÉS de lastfm.sql. Es repetible.
-- =============================================================================

-- ---------------------------------------------------------------- 1. Modos de juego
-- (Solo se agregan valores; no se usan en este mismo archivo.)
alter type public.game_type add value if not exists 'quien_canta';
alter type public.game_type add value if not exists 'adivina_artista';
alter type public.game_type add value if not exists 'portada';
alter type public.game_type add value if not exists 'anio';
alter type public.game_type add value if not exists 'intruso';
alter type public.game_type add value if not exists 'relampago';
alter type public.game_type add value if not exists 'mezcla';

-- ---------------------------------------------------------------- 2. Perfil de otra persona
-- Lo que ves al abrir el perfil de un amigo o una conexión: su música
-- favorita, lo que escucha últimamente (solo amigos y conexiones), su rango y
-- su compatibilidad contigo.
create or replace function public.person_profile(p_user uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  close_to_me boolean;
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
    'top_artists', case when close_to_me then to_jsonb(array(
                 select a.name from listened_artists la join artists a on a.id = la.artist_id
                 where la.user_id = p.id order by la.plays desc limit 10)) else '[]'::jsonb end,
    'recent', case when close_to_me then coalesce((
                 select jsonb_agg(song_json(t.song_id) || jsonb_build_object('plays', t.plays)
                                  order by t.listened_at desc)
                 from (select l.song_id, l.plays, l.listened_at from listens l
                       where l.user_id = p.id and l.listened_at > now() - interval '30 days'
                       order by l.listened_at desc limit 15) t), '[]'::jsonb)
               else '[]'::jsonb end,
    'can_see_listening', close_to_me,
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

-- ---------------------------------------------------------------- 3. Notificaciones
create table if not exists public.notifications (
  id         bigint generated always as identity primary key,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  -- mensaje | solicitud | amistad | conexion | me_gusta | ranking
  kind       text not null,
  title      text not null,
  body       text not null default '',
  data       jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  read_at    timestamptz
);
create index if not exists notifications_user_idx on public.notifications (user_id, created_at desc);
alter table public.notifications enable row level security;
drop policy if exists notifications_read on public.notifications;
create policy notifications_read on public.notifications for select to authenticated
  using (user_id = auth.uid());

-- Para que la app las reciba al instante (Supabase Realtime).
do $$ begin
  alter publication supabase_realtime add table public.notifications;
exception when duplicate_object then null;
end $$;

create or replace function public.notify_user(
  p_user uuid, p_kind text, p_title text, p_body text, p_data jsonb default '{}'::jsonb)
returns void language sql security definer set search_path = public as $$
  insert into notifications (user_id, kind, title, body, data)
  values (p_user, p_kind, left(p_title, 120), left(coalesce(p_body, ''), 300),
          coalesce(p_data, '{}'::jsonb));
$$;

-- a) Mensaje nuevo → a la otra persona de la conversación.
create or replace function public.trg_notify_message() returns trigger
language plpgsql security definer set search_path = public as $$
declare other uuid; sender text; song text;
begin
  select case when k.user_a = new.sender_id then k.user_b else k.user_a end
    into other
  from conversations c join connections k on k.id = c.connection_id
  where c.id = new.conversation_id;
  if other is null then return new; end if;
  select name into sender from profiles where id = new.sender_id;
  if new.song_id is not null then
    select '♪ ' || s.title || ' — ' || a.name into song
    from songs s join artists a on a.id = s.artist_id where s.id = new.song_id;
  end if;
  perform notify_user(other, 'mensaje', coalesce(sender, 'Mensaje nuevo'),
                      coalesce(new.body, song, 'Te envió una canción'),
                      jsonb_build_object('conversation_id', new.conversation_id,
                                         'from_id', new.sender_id));
  return new;
end $$;
drop trigger if exists notify_message on public.messages;
create trigger notify_message after insert on public.messages
  for each row execute function public.trg_notify_message();

-- b) Solicitud de amistad y solicitud aceptada.
create or replace function public.trg_notify_friendship() returns trigger
language plpgsql security definer set search_path = public as $$
declare target uuid; who text; who_id uuid;
begin
  if tg_op = 'INSERT' and new.status = 'pendiente' then
    target := case when new.user_a = new.requested_by then new.user_b else new.user_a end;
    who_id := new.requested_by;
    select name into who from profiles where id = who_id;
    perform notify_user(target, 'solicitud', 'Solicitud de amistad',
                        coalesce(who, 'Alguien') || ' quiere ser tu amigo',
                        jsonb_build_object('from_id', who_id));
  elsif tg_op = 'UPDATE' and new.status = 'aceptada' and old.status <> 'aceptada' then
    who_id := case when new.user_a = new.requested_by then new.user_b else new.user_a end;
    select name into who from profiles where id = who_id;
    perform notify_user(new.requested_by, 'amistad', '¡Nueva amistad!',
                        coalesce(who, 'Alguien') || ' aceptó tu solicitud',
                        jsonb_build_object('from_id', who_id));
  end if;
  return new;
end $$;
drop trigger if exists notify_friendship on public.friendships;
create trigger notify_friendship after insert or update on public.friendships
  for each row execute function public.trg_notify_friendship();

-- c) Conexión nueva (los dos se dieron "Me gusta").
create or replace function public.trg_notify_connection() returns trigger
language plpgsql security definer set search_path = public as $$
declare na text; nb text;
begin
  if new.status = 'aceptada'
     and (tg_op = 'INSERT' or old.status is distinct from 'aceptada') then
    select name into na from profiles where id = new.user_a;
    select name into nb from profiles where id = new.user_b;
    perform notify_user(new.user_a, 'conexion', '¡Nueva conexión!',
                        'Tú y ' || coalesce(nb, 'alguien') || ' conectaron por su música',
                        jsonb_build_object('from_id', new.user_b));
    perform notify_user(new.user_b, 'conexion', '¡Nueva conexión!',
                        'Tú y ' || coalesce(na, 'alguien') || ' conectaron por su música',
                        jsonb_build_object('from_id', new.user_a));
  end if;
  return new;
end $$;
drop trigger if exists notify_connection on public.connections;
create trigger notify_connection after insert or update on public.connections
  for each row execute function public.trg_notify_connection();

-- d) "Me gusta" recibido (anónimo; si es mutuo ya avisa la conexión).
create or replace function public.trg_notify_like() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.kind = 'me_gusta'
     and (tg_op = 'INSERT' or old.kind is distinct from 'me_gusta')
     and not exists (select 1 from reactions r
                     where r.from_user = new.to_user and r.to_user = new.from_user
                       and r.kind = 'me_gusta') then
    perform notify_user(new.to_user, 'me_gusta', 'A alguien le gusta tu música',
                        'Entra a Inicio para descubrir quién puede ser', '{}'::jsonb);
  end if;
  return new;
end $$;
drop trigger if exists notify_like on public.reactions;
create trigger notify_like after insert or update on public.reactions
  for each row execute function public.trg_notify_like();

-- e) Ranking: avisa a tus amigos cuando los superas en la temporada.
create or replace function public.trg_notify_ranking() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  after_pts int;
  before_pts int;
  who text;
  f record;
begin
  select coalesce(sum(score), 0) into after_pts
    from game_matches where user_id = new.user_id and season = new.season;
  before_pts := after_pts - new.score;
  select name into who from profiles where id = new.user_id;
  for f in
    select case when fr.user_a = new.user_id then fr.user_b else fr.user_a end as fid
    from friendships fr
    where new.user_id in (fr.user_a, fr.user_b) and fr.status = 'aceptada'
  loop
    declare their int;
    begin
      select coalesce(sum(score), 0) into their
        from game_matches where user_id = f.fid and season = new.season;
      if their > 0 and before_pts <= their and after_pts > their then
        perform notify_user(f.fid, 'ranking', coalesce(who, 'Un amigo') || ' te superó en el ranking',
          'Ahora tiene ' || after_pts || ' pts y tú ' || their || '. ¡Juega para recuperar tu lugar!',
          jsonb_build_object('from_id', new.user_id));
      end if;
    end;
  end loop;
  return new;
end $$;
drop trigger if exists notify_ranking on public.game_matches;
create trigger notify_ranking after insert on public.game_matches
  for each row execute function public.trg_notify_ranking();

-- Mis notificaciones (más nuevas primero). Borra las de más de 30 días.
create or replace function public.my_notifications(p_limit int default 50)
returns setof public.notifications
language plpgsql security definer set search_path = public as $$
begin
  delete from notifications where user_id = auth.uid() and created_at < now() - interval '30 days';
  return query
    select * from notifications where user_id = auth.uid()
    order by created_at desc limit greatest(1, least(p_limit, 200));
end $$;

-- Marcar como leídas (todas, o solo las de p_ids).
create or replace function public.mark_notifications_read(p_ids bigint[] default null)
returns void language sql security definer set search_path = public as $$
  update notifications set read_at = now()
  where user_id = auth.uid() and read_at is null
    and (p_ids is null or id = any (p_ids));
$$;

-- ---------------------------------------------------------------- Permisos
revoke all on function public.person_profile(uuid) from public, anon;
revoke all on function public.notify_user(uuid, text, text, text, jsonb) from public, anon, authenticated;
revoke all on function public.my_notifications(int) from public, anon;
revoke all on function public.mark_notifications_read(bigint[]) from public, anon;
grant execute on function public.person_profile(uuid) to authenticated;
grant execute on function public.my_notifications(int) to authenticated;
grant execute on function public.mark_notifications_read(bigint[]) to authenticated;
grant select on public.notifications to authenticated;
