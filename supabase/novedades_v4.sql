-- =============================================================================
-- NOVEDADES V4 — comentarios en el feed.
-- Ejecútalo UNA vez en el SQL Editor (se puede repetir). Requiere novedades_v3.sql.
-- =============================================================================

create table if not exists public.post_comments (
  id         uuid primary key default gen_random_uuid(),
  post_id    uuid not null references public.posts(id) on delete cascade,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  body       text not null check (char_length(body) between 1 and 200),
  hidden     boolean not null default false,   -- lo oculta moderación
  created_at timestamptz not null default now()
);
create index if not exists post_comments_post_idx on public.post_comments (post_id, created_at);
alter table public.post_comments enable row level security;   -- solo por funciones

alter table public.reports add column if not exists target_comment_id uuid
  references public.post_comments(id) on delete set null;

-- Comentar (solo quien puede ver la publicación).
create or replace function public.add_comment(p_post uuid, p_body text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); b text := btrim(coalesce(p_body, '')); last_at timestamptz; today int; sus timestamptz;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if char_length(b) < 1 or char_length(b) > 200 then
    raise exception 'Escribe entre 1 y 200 caracteres';
  end if;
  if not can_see_post(p_post) then raise exception 'Esta publicación no está disponible'; end if;
  select suspended_until into sus from profiles where id = me;
  if sus is not null and sus > now() then raise exception 'Tu cuenta está suspendida'; end if;
  select max(created_at), count(*) filter (where created_at > now() - interval '1 day')
    into last_at, today from post_comments where user_id = me;
  if last_at is not null and last_at > now() - interval '5 seconds' then
    raise exception 'Espera unos segundos antes de comentar otra vez';
  end if;
  if today >= 80 then raise exception 'Llegaste al límite de comentarios de hoy'; end if;
  insert into post_comments (post_id, user_id, body) values (p_post, me, b);
  return jsonb_build_object('comments',
    (select count(*) from post_comments where post_id = p_post and not hidden));
end $$;

-- Comentarios de una publicación (del más viejo al más nuevo).
create or replace function public.post_comments(p_post uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare owner uuid;
begin
  if not can_see_post(p_post) then raise exception 'Esta publicación no está disponible'; end if;
  select user_id into owner from posts where id = p_post;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', c.id, 'user_id', c.user_id, 'name', pr.name, 'body', c.body,
             'created_at', c.created_at, 'mine', c.user_id = auth.uid(),
             'can_delete', c.user_id = auth.uid() or owner = auth.uid(),
             'frame', equipped_value(w.equipped_frame),
             'badge', equipped_value(w.equipped_badge))
           order by c.created_at)
    from post_comments c
    join profiles pr on pr.id = c.user_id and pr.is_active
    left join wallets w on w.user_id = c.user_id
    where c.post_id = p_post and not c.hidden
      and not is_blocked_between(auth.uid(), c.user_id)), '[]'::jsonb);
end $$;

-- Borra un comentario: su autor o el autor de la publicación.
create or replace function public.delete_comment(p_id uuid) returns void
language sql security definer set search_path = public as $$
  delete from post_comments c
  where c.id = p_id
    and (c.user_id = auth.uid()
         or exists (select 1 from posts po where po.id = c.post_id and po.user_id = auth.uid()));
$$;

-- Reportar un comentario.
create or replace function public.report_comment(p_id uuid, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); c post_comments; r text := btrim(coalesce(p_reason, ''));
begin
  if me is null then raise exception 'No autenticado'; end if;
  select * into c from post_comments where id = p_id and not hidden;
  if c.id is null or not can_see_post(c.post_id) then raise exception 'Este comentario no está disponible'; end if;
  if c.user_id = me then raise exception 'No puedes reportar tu propio comentario'; end if;
  if exists (select 1 from reports where reporter_id = me and target_comment_id = p_id) then
    raise exception 'Ya reportaste este comentario';
  end if;
  if r = '' then r := 'Contenido inapropiado'; end if;
  insert into reports (reporter_id, target_type, target_user_id, target_post_id, target_comment_id, title, reason)
  values (me, 'perfil', c.user_id, c.post_id, p_id, 'Comentario reportado',
          left(left(r, 150) || E'\n\nComentario: "' || left(c.body, 200) || '"', 500));
end $$;

-- El feed ahora trae cuántos comentarios tiene cada publicación.
create or replace function public.feed(p_limit int default 30, p_before timestamptz default null)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(t.x order by t.at desc), '[]'::jsonb)
  from (
    select po.created_at as at,
           jsonb_build_object(
             'id', po.id, 'user_id', po.user_id, 'name', pr.name, 'body', po.body,
             'song', po.song, 'created_at', po.created_at,
             'likes', (select count(*) from post_likes l where l.post_id = po.id),
             'comments', (select count(*) from post_comments c where c.post_id = po.id and not c.hidden),
             'liked', exists (select 1 from post_likes l where l.post_id = po.id and l.user_id = auth.uid()),
             'mine', po.user_id = auth.uid(),
             'frame', equipped_value(w.equipped_frame),
             'badge', equipped_value(w.equipped_badge)) as x
    from posts po
    join profiles pr on pr.id = po.user_id and pr.is_active
    left join wallets w on w.user_id = po.user_id
    where not po.hidden
      and (po.user_id = auth.uid() or po.user_id in (select * from my_friend_ids()))
      and not is_blocked_between(auth.uid(), po.user_id)
      and (p_before is null or po.created_at < p_before)
    order by po.created_at desc
    limit least(greatest(coalesce(p_limit, 30), 1), 60)) t;
$$;

-- Moderación: al retirar contenido o suspender, también se oculta el comentario reportado.
create or replace function public.resolve_report(p_report uuid, p_action resolution_action, p_notes text)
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
  if p_action in ('retirada_contenido', 'suspension') then
    if r.target_comment_id is not null then
      update post_comments set hidden = true where id = r.target_comment_id;
    elsif r.target_post_id is not null then
      update posts set hidden = true where id = r.target_post_id;
    end if;
  end if;
  perform log_audit('resolve_report', 'reports', p_report::text,
                    jsonb_build_object('action', p_action));
end $$;

revoke all on function public.add_comment(uuid, text) from public, anon;
revoke all on function public.post_comments(uuid) from public, anon;
revoke all on function public.delete_comment(uuid) from public, anon;
revoke all on function public.report_comment(uuid, text) from public, anon;
grant execute on function public.add_comment(uuid, text) to authenticated;
grant execute on function public.post_comments(uuid) to authenticated;
grant execute on function public.delete_comment(uuid) to authenticated;
grant execute on function public.report_comment(uuid, text) to authenticated;
