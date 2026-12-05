-- =============================================================================
-- FOTOS DE PERFIL + CHAT CON AMIGOS + BORRAR CONVERSACIONES
--
-- Ejecuta este archivo UNA vez en el SQL Editor de Supabase, después de los
-- demás (schema, fix_grants, social, juegos_amigos, novedades, musica_real,
-- escuchando...). Es repetible.
-- =============================================================================

-- ============================================================ 1. FOTOS DE PERFIL
-- Bucket público "avatars": cada persona guarda solo en su carpeta  <user_id>/avatar.jpg
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', true, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = true, file_size_limit = 2097152,
      allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

drop policy if exists avatars_insert_own on storage.objects;
drop policy if exists avatars_update_own on storage.objects;
drop policy if exists avatars_delete_own on storage.objects;
create policy avatars_insert_own on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
create policy avatars_update_own on storage.objects for update to authenticated
  using      (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
create policy avatars_delete_own on storage.objects for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

-- ============================================================ 2. CHAT CON AMIGOS
-- Una conversación ahora puede ser de una conexión O de una amistad.
alter table public.conversations alter column connection_id drop not null;
alter table public.conversations
  add column if not exists friend_a uuid references public.profiles(id) on delete cascade,
  add column if not exists friend_b uuid references public.profiles(id) on delete cascade;
alter table public.conversations drop constraint if exists conversations_kind_check;
alter table public.conversations add constraint conversations_kind_check check (
  (connection_id is not null and friend_a is null and friend_b is null)
  or (connection_id is null and friend_a is not null and friend_b is not null and friend_a < friend_b));
create unique index if not exists conversations_friends_uidx
  on public.conversations (friend_a, friend_b) where friend_a is not null;

-- ¿Soy parte de esta conversación? (aunque esté cerrada o bloqueada)
create or replace function public.is_conversation_member(conv uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from conversations c
    left join connections k on k.id = c.connection_id
    where c.id = conv
      and (auth.uid() in (k.user_a, k.user_b) or auth.uid() in (c.friend_a, c.friend_b)));
$$;

-- ¿Puedo ver y escribir en esta conversación?
create or replace function public.can_access_conversation(conv uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from conversations c
    join connections k on k.id = c.connection_id
    where c.id = conv and not c.closed and k.status = 'aceptada'
      and auth.uid() in (k.user_a, k.user_b)
      and not is_blocked_between(k.user_a, k.user_b))
  or exists (
    select 1 from conversations c
    join friendships f on f.user_a = c.friend_a and f.user_b = c.friend_b
    where c.id = conv and not c.closed and f.status = 'aceptada'
      and auth.uid() in (f.user_a, f.user_b)
      and not is_blocked_between(f.user_a, f.user_b));
$$;

-- Abre (o crea) el chat con un amigo. Si ya son conexión, usa ese mismo chat.
create or replace function public.open_friend_conversation(p_friend uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); a uuid; b uuid; cid uuid;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if p_friend is null or p_friend = me then raise exception 'Persona no válida'; end if;
  a := least(me, p_friend); b := greatest(me, p_friend);
  if not exists (select 1 from friendships f
                 where f.user_a = a and f.user_b = b and f.status = 'aceptada') then
    raise exception 'Solo puedes escribirle a tus amigos';
  end if;
  if is_blocked_between(me, p_friend) then raise exception 'Este chat no está disponible'; end if;

  select c.id into cid from conversations c
    join connections k on k.id = c.connection_id
   where k.user_a = a and k.user_b = b and k.status = 'aceptada' and not c.closed;
  if cid is not null then return cid; end if;

  insert into conversations (friend_a, friend_b) values (a, b)
  on conflict (friend_a, friend_b) where friend_a is not null
    do update set closed = false
  returning id into cid;
  return cid;
end $$;

-- Avisar al otro cuando llega un mensaje (ahora también en chats de amigos).
create or replace function public.trg_notify_message() returns trigger
language plpgsql security definer set search_path = public as $$
declare other uuid; sender text; song text;
begin
  select case
           when c.connection_id is not null then
             (select case when k.user_a = new.sender_id then k.user_b else k.user_a end
                from connections k where k.id = c.connection_id)
           else case when c.friend_a = new.sender_id then c.friend_b else c.friend_a end
         end
    into other
  from conversations c where c.id = new.conversation_id;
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

-- ============================================================ 3. BORRAR CONVERSACIONES
-- "Eliminar" borra la conversación SOLO para quien la elimina: la otra persona
-- sigue viendo la suya. Si la otra persona escribe después, el chat reaparece
-- con los mensajes nuevos.
create table if not exists public.conversation_clears (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id         uuid not null references public.profiles(id) on delete cascade,
  cleared_at      timestamptz not null default now(),
  primary key (conversation_id, user_id)
);
alter table public.conversation_clears enable row level security;
drop policy if exists conversation_clears_own on public.conversation_clears;
create policy conversation_clears_own on public.conversation_clears for select to authenticated
  using (user_id = auth.uid());

create or replace function public.delete_conversation(p_conversation uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if not is_conversation_member(p_conversation) then
    raise exception 'Esta conversación no está disponible';
  end if;
  insert into conversation_clears (conversation_id, user_id, cleared_at)
  values (p_conversation, auth.uid(), now())
  on conflict (conversation_id, user_id) do update set cleared_at = now();
end $$;

-- Mensajes de una conversación (sin los que borré).
create or replace function public.get_messages(p_conversation uuid, p_limit int default 200)
returns table (id uuid, sender_id uuid, body text, song_title text, song_artist text,
               song_external_id text, song_isrc text, song_cover text, sent_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
declare since timestamptz;
begin
  if not can_access_conversation(p_conversation) then
    raise exception 'Esta conversación no está disponible';
  end if;
  select coalesce(max(cl.cleared_at), '-infinity'::timestamptz) into since
    from conversation_clears cl
   where cl.conversation_id = p_conversation and cl.user_id = auth.uid();
  return query
    select * from (
      select m.id, m.sender_id, m.body, sg.title, ar.name, sg.external_id, sg.isrc, sg.cover_url, m.sent_at
      from messages m
      left join songs sg on sg.id = m.song_id
      left join artists ar on ar.id = sg.artist_id
      where m.conversation_id = p_conversation and m.sent_at > since
      order by m.sent_at desc
      limit greatest(1, least(p_limit, 500))) t
    order by t.sent_at;
end $$;

-- ============================================================ 4. LISTA DE CHATS
-- Todos mis chats (conexiones + amigos), sin los que borré y no han vuelto a escribir.
create or replace function public.my_chats()
returns table (
  other_id uuid, other_name text, other_username text, other_bio text, other_age int,
  compatibility int, shared_genres text[], conversation_id uuid, kind text,
  last_body text, last_song_title text, last_at timestamptz, unread int)
language sql stable security definer set search_path = public as $$
  with convs as (
    select c.id as cid, c.created_at as created, 'conexion'::text as kind,
           case when k.user_a = auth.uid() then k.user_b else k.user_a end as other
    from conversations c join connections k on k.id = c.connection_id
    where k.status = 'aceptada' and auth.uid() in (k.user_a, k.user_b) and not c.closed
    union all
    select c.id, c.created_at, 'amistad'::text,
           case when f.user_a = auth.uid() then f.user_b else f.user_a end
    from conversations c
    join friendships f on f.user_a = c.friend_a and f.user_b = c.friend_b
    where f.status = 'aceptada' and auth.uid() in (f.user_a, f.user_b) and not c.closed),
  chat_rows as (
    select v.cid, v.created, v.kind, v.other, o.name, mp.username, mp.bio,
           case when s.show_age then extract(year from age(o.birth_date))::int end as yrs,
           cl.cleared_at, lm.body, lm.song_id, lm.sent_at
    from convs v
    join profiles o on o.id = v.other and o.is_active
    join music_profiles mp on mp.user_id = o.id
    join user_settings s on s.user_id = o.id
    left join conversation_clears cl
           on cl.conversation_id = v.cid and cl.user_id = auth.uid()
    left join lateral (
      select m.body, m.song_id, m.sent_at from messages m
      where m.conversation_id = v.cid
        and m.sent_at > coalesce(cl.cleared_at, '-infinity'::timestamptz)
      order by m.sent_at desc limit 1) lm on true
    where not is_blocked_between(auth.uid(), v.other)
      and (cl.cleared_at is null or lm.sent_at is not null)),
  one_per_person as (
    select distinct on (r.other) r.*
    from chat_rows r
    order by r.other, (r.kind = 'conexion') desc, coalesce(r.sent_at, r.created) desc)
  select r.other, r.name, r.username, r.bio, r.yrs,
         compat(auth.uid(), r.other),
         array(select g.name from genres g
               join profile_genres x on x.genre_id = g.id and x.user_id = r.other
               join profile_genres y on y.genre_id = g.id and y.user_id = auth.uid()),
         r.cid, r.kind, r.body, sg.title, coalesce(r.sent_at, r.created),
         coalesce((select count(*)::int from messages m
                   where m.conversation_id = r.cid and m.sender_id <> auth.uid()
                     and m.read_at is null
                     and m.sent_at > coalesce(r.cleared_at, '-infinity'::timestamptz)), 0)
  from one_per_person r
  left join songs sg on sg.id = r.song_id
  order by coalesce(r.sent_at, r.created) desc;
$$;

-- ============================================================ 5. PERMISOS
revoke all on function public.is_conversation_member(uuid) from public, anon;
revoke all on function public.open_friend_conversation(uuid) from public, anon;
revoke all on function public.delete_conversation(uuid) from public, anon;
revoke all on function public.get_messages(uuid, int) from public, anon;
revoke all on function public.my_chats() from public, anon;
grant execute on function public.is_conversation_member(uuid) to authenticated;
grant execute on function public.open_friend_conversation(uuid) to authenticated;
grant execute on function public.delete_conversation(uuid) to authenticated;
grant execute on function public.get_messages(uuid, int) to authenticated;
grant execute on function public.my_chats() to authenticated;
grant execute on function public.can_access_conversation(uuid) to authenticated;
grant select on public.conversation_clears to authenticated;
