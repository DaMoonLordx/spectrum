-- =============================================================================
-- NOVEDADES V3 — ejecútalo UNA vez en el SQL Editor de Supabase (se puede repetir).
--   1. Feed de pensamientos con música (solo amigos), con "me gusta".
--   2. Reportes reales (perfiles y publicaciones) que ven operadores/administradores.
--   3. Bloqueos reales (bloquear, desbloquear, lista).
--   4. Trivias: las preguntas repetidas ya no suman puntos + tope diario.
--   5. Más recompensas en la tienda.
-- Requisito: haber corrido antes schema.sql, juegos_amigos.sql y social.sql.
-- =============================================================================

-- ------------------------------------------------------------------ 1. FEED
create table if not exists public.posts (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles(id) on delete cascade,
  body       text not null check (char_length(body) between 1 and 280),
  song       jsonb,
  hidden     boolean not null default false,   -- lo oculta moderación
  created_at timestamptz not null default now()
);
create index if not exists posts_created_idx on public.posts (created_at desc);
create index if not exists posts_user_idx on public.posts (user_id, created_at desc);
alter table public.posts enable row level security;   -- sin políticas: solo por funciones

create table if not exists public.post_likes (
  post_id    uuid not null references public.posts(id) on delete cascade,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);
alter table public.post_likes enable row level security;

-- ¿Puedo ver esta publicación? (mía, o de un amigo, sin bloqueos, sin ocultar)
create or replace function public.can_see_post(p_post uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from posts po
    where po.id = p_post and not po.hidden
      and (po.user_id = auth.uid() or po.user_id in (select * from my_friend_ids()))
      and not is_blocked_between(auth.uid(), po.user_id));
$$;

create or replace function public.create_post(p_body text, p_song jsonb default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); b text := btrim(coalesce(p_body, '')); last_at timestamptz; today int; sus timestamptz;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if char_length(b) < 1 or char_length(b) > 280 then
    raise exception 'Escribe entre 1 y 280 caracteres';
  end if;
  select suspended_until into sus from profiles where id = me;
  if sus is not null and sus > now() then raise exception 'Tu cuenta está suspendida'; end if;
  select max(created_at), count(*) filter (where created_at > now() - interval '1 day')
    into last_at, today from posts where user_id = me;
  if last_at is not null and last_at > now() - interval '15 seconds' then
    raise exception 'Espera unos segundos antes de publicar otra vez';
  end if;
  if today >= 30 then raise exception 'Llegaste al límite de publicaciones de hoy'; end if;
  if p_song is not null and (jsonb_typeof(p_song) <> 'object' or length(p_song::text) > 4000) then
    p_song := null;
  end if;
  insert into posts (user_id, body, song) values (me, b, p_song);
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.feed(p_limit int default 30, p_before timestamptz default null)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(t.x order by t.at desc), '[]'::jsonb)
  from (
    select po.created_at as at,
           jsonb_build_object(
             'id', po.id, 'user_id', po.user_id, 'name', pr.name, 'body', po.body,
             'song', po.song, 'created_at', po.created_at,
             'likes', (select count(*) from post_likes l where l.post_id = po.id),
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

create or replace function public.delete_post(p_id uuid) returns void
language sql security definer set search_path = public as $$
  delete from posts where id = p_id and user_id = auth.uid();
$$;

create or replace function public.toggle_post_like(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); had boolean;
begin
  if me is null then raise exception 'No autenticado'; end if;
  if not can_see_post(p_id) then raise exception 'Esta publicación no está disponible'; end if;
  select exists (select 1 from post_likes where post_id = p_id and user_id = me) into had;
  if had then delete from post_likes where post_id = p_id and user_id = me;
  else insert into post_likes (post_id, user_id) values (p_id, me); end if;
  return jsonb_build_object('liked', not had,
    'likes', (select count(*) from post_likes where post_id = p_id));
end $$;

-- ---------------------------------------------------------------- 2. REPORTES
alter table public.reports add column if not exists target_post_id uuid
  references public.posts(id) on delete set null;

-- Reportar a una persona (desde su perfil, el chat o el feed).
create or replace function public.submit_report(p_user uuid, p_title text, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); t text := btrim(coalesce(p_title, '')); r text := btrim(coalesce(p_reason, ''));
begin
  if me is null then raise exception 'No autenticado'; end if;
  if p_user = me then raise exception 'No puedes reportarte a ti mismo'; end if;
  if char_length(t) < 3 then t := 'Reporte de usuario'; end if;
  if char_length(r) < 10 then r := rpad(r, 10, '.'); end if;
  if exists (select 1 from reports where reporter_id = me and target_user_id = p_user
             and status in ('pendiente', 'en_revision')) then
    raise exception 'Ya reportaste a esta persona; lo estamos revisando';
  end if;
  if (select count(*) from reports where reporter_id = me and created_at > now() - interval '1 day') >= 10 then
    raise exception 'Llegaste al límite de reportes de hoy';
  end if;
  insert into reports (reporter_id, target_type, target_user_id, title, reason)
  values (me, 'perfil', p_user, left(t, 80), left(r, 500));
end $$;

-- Reportar una publicación del feed.
create or replace function public.report_post(p_id uuid, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); po posts; r text := btrim(coalesce(p_reason, ''));
begin
  if me is null then raise exception 'No autenticado'; end if;
  select * into po from posts where id = p_id;
  if po.id is null or not can_see_post(p_id) then raise exception 'Esta publicación no está disponible'; end if;
  if po.user_id = me then raise exception 'No puedes reportar tu propia publicación'; end if;
  if exists (select 1 from reports where reporter_id = me and target_post_id = p_id) then
    raise exception 'Ya reportaste esta publicación';
  end if;
  if r = '' then r := 'Contenido inapropiado'; end if;
  insert into reports (reporter_id, target_type, target_user_id, target_post_id, title, reason)
  values (me, 'perfil', po.user_id, p_id, 'Publicación reportada',
          left(left(r, 150) || E'\n\nPublicación: "' || left(po.body, 250) || '"', 500));
end $$;

-- Cola para moderación (solo operadores y administradores).
create or replace function public.admin_reports() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_staff() then raise exception 'Sin permiso'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', r.id, 'title', r.title, 'reported_user', coalesce(p.name, 'Usuario'),
      'reason', r.reason, 'created_at', r.created_at, 'post_id', r.target_post_id)
      order by r.created_at)
    from reports r join profiles p on p.id = r.target_user_id
    where r.status in ('pendiente', 'en_revision')), '[]'::jsonb);
end $$;

create or replace function public.admin_resolutions() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_staff() then raise exception 'Sin permiso'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'report_id', r.id, 'title', r.title, 'reported_user', coalesce(p.name, 'Usuario'),
      'action', rs.action, 'notes', rs.notes, 'resolved_at', rs.resolved_at,
      'resolved_by', coalesce(op.name, 'Moderación'))
      order by rs.resolved_at desc)
    from resolutions rs
    join reports r on r.id = rs.report_id
    join profiles p on p.id = r.target_user_id
    left join profiles op on op.id = rs.operator_id), '[]'::jsonb);
end $$;

-- Igual que antes, y además oculta la publicación cuando se retira contenido
-- o se suspende a la persona.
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
  if p_action in ('retirada_contenido', 'suspension') and r.target_post_id is not null then
    update posts set hidden = true where id = r.target_post_id;
  end if;
  perform log_audit('resolve_report', 'reports', p_report::text,
                    jsonb_build_object('action', p_action));
end $$;

-- ---------------------------------------------------------------- 3. BLOQUEOS
create or replace function public.my_blocks() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'user_id', b.blocked, 'name', p.name, 'blocked_at', b.created_at)
           order by b.created_at desc), '[]'::jsonb)
  from blocks b join profiles p on p.id = b.blocked
  where b.blocker = auth.uid() and b.active;
$$;

-- ------------------------------------------- 4. TRIVIAS SIN PUNTOS REPETIDOS
create table if not exists public.seen_questions (
  user_id uuid not null references public.profiles(id) on delete cascade,
  qid     text not null,
  seen_at timestamptz not null default now(),
  primary key (user_id, qid)
);
alter table public.seen_questions enable row level security;

drop function if exists public.submit_game_score(text, int, int, text);

-- p_qids: ids de las preguntas ACERTADAS. Una pregunta acertada en los últimos
-- 7 días ya no suma puntos. Además hay un tope de puntos por día.
create or replace function public.submit_game_score(
  p_game text, p_points int, p_correct int, p_difficulty text default 'media',
  p_qids text[] default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid(); last_at timestamptz;
  c int; n_new int := 0; awarded int; today_sum int; daily_cap constant int := 3000;
  ids text[];
begin
  if me is null then raise exception 'No autenticado'; end if;
  if p_points is null or p_points < 0 or p_points > 1500 then
    raise exception 'Puntaje no válido';
  end if;
  select max(played_at) into last_at from game_matches where user_id = me;
  if last_at is not null and last_at > now() - interval '20 seconds' then
    raise exception 'Espera unos segundos antes de guardar otra partida';
  end if;

  c := greatest(0, least(coalesce(p_correct, 0), 20));
  select coalesce(array_agg(distinct q), '{}') into ids
  from unnest(coalesce(p_qids, '{}')) q where q is not null and char_length(q) between 1 and 64;
  ids := ids[1:20];

  select count(*) into n_new from unnest(ids) q
  where not exists (select 1 from seen_questions s
                    where s.user_id = me and s.qid = q and s.seen_at > now() - interval '7 days');

  awarded := case when c = 0 then 0
                  else floor(p_points * least(n_new::numeric / c, 1))::int end;

  select coalesce(sum(score), 0) into today_sum from game_matches
  where user_id = me and played_at > date_trunc('day', now() at time zone 'America/Mexico_City') at time zone 'America/Mexico_City';
  awarded := least(awarded, greatest(0, daily_cap - today_sum));

  insert into seen_questions (user_id, qid)
  select me, q from unnest(ids) q
  on conflict (user_id, qid) do update
    set seen_at = case when seen_questions.seen_at < now() - interval '7 days'
                       then now() else seen_questions.seen_at end;
  delete from seen_questions where user_id = me and seen_at < now() - interval '30 days';

  insert into game_matches (user_id, game, difficulty, score, correct, season)
  values (me, p_game::game_type,
          coalesce(nullif(p_difficulty, ''), 'media')::difficulty_level,
          awarded, c, current_season());

  return game_status() || jsonb_build_object(
    'awarded', awarded, 'requested', p_points,
    'repeated', greatest(c - n_new, 0), 'capped', awarded < floor(p_points * least(n_new::numeric / greatest(c, 1), 1))::int);
end $$;

-- ---------------------------------------------------------- 5. MÁS RECOMPENSAS
insert into public.reward_items (code, kind, name, description, price, value) values
  ('marco_perla',     'marco',    'Marco perla',       'Un borde blanco elegante',              200, '#F8FAFC'),
  ('marco_lima',      'marco',    'Marco lima',        'Verde limón fosforescente',             250, '#A3E635'),
  ('marco_atardecer', 'marco',    'Marco atardecer',   'Naranja de fin de tarde',               300, '#FB923C'),
  ('marco_esmeralda', 'marco',    'Marco esmeralda',   'Verde profundo',                        300, '#10B981'),
  ('marco_fuego',     'marco',    'Marco fuego',       'Rojo intenso',                          350, '#EF4444'),
  ('marco_hielo',     'marco',    'Marco hielo',       'Azul helado',                           350, '#93C5FD'),
  ('marco_plata',     'marco',    'Marco plateado',    'Para quienes llevan tiempo aquí',       450, '#CBD5E1'),
  ('marco_galaxia',   'marco',    'Marco galaxia',     'Índigo del espacio',                    700, '#6366F1'),
  ('marco_rubi',      'marco',    'Marco rubí',        'Carmesí de coleccionista',              800, '#E11D48'),
  ('marco_diamante',  'marco',    'Marco diamante',    'El más brillante de la tienda',        1200, '#67E8F9'),
  ('ins_nota',        'insignia', 'Nota musical',      'Insignia 🎵 junto a tu nombre',          80, '🎵'),
  ('ins_radio',       'insignia', 'Radio',             'Insignia 📻 junto a tu nombre',         130, '📻'),
  ('ins_partitura',   'insignia', 'Partitura',         'Insignia 🎼 junto a tu nombre',         140, '🎼'),
  ('ins_guitarra',    'insignia', 'Guitarrista',       'Insignia 🎸 junto a tu nombre',         150, '🎸'),
  ('ins_piano',       'insignia', 'Pianista',          'Insignia 🎹 junto a tu nombre',         150, '🎹'),
  ('ins_bateria',     'insignia', 'Baterista',         'Insignia 🥁 junto a tu nombre',         150, '🥁'),
  ('ins_trompeta',    'insignia', 'Trompetista',       'Insignia 🎺 junto a tu nombre',         160, '🎺'),
  ('ins_violin',      'insignia', 'Violinista',        'Insignia 🎻 junto a tu nombre',         170, '🎻'),
  ('ins_luna',        'insignia', 'Noctámbulo',        'Insignia 🌙 junto a tu nombre',         200, '🌙'),
  ('ins_estrella',    'insignia', 'Estrella',          'Insignia ⭐ junto a tu nombre',         220, '⭐'),
  ('ins_rayo',        'insignia', 'Energía',           'Insignia ⚡ junto a tu nombre',         260, '⚡'),
  ('ins_arcoiris',    'insignia', 'Arcoíris',          'Insignia 🌈 junto a tu nombre',         280, '🌈'),
  ('ins_bailarin',    'insignia', 'Rey de la pista',   'Insignia 🕺 junto a tu nombre',         300, '🕺'),
  ('ins_cohete',      'insignia', 'Despegue',          'Insignia 🚀 junto a tu nombre',         300, '🚀'),
  ('ins_cerebro',     'insignia', 'Maestro de trivia', 'Insignia 🧠 junto a tu nombre',         330, '🧠'),
  ('ins_calavera',    'insignia', 'Rockero',           'Insignia 💀 junto a tu nombre',         350, '💀'),
  ('ins_alien',       'insignia', 'De otro planeta',   'Insignia 👽 junto a tu nombre',         400, '👽'),
  ('ins_trofeo',      'insignia', 'Campeón',           'Insignia 🏆 junto a tu nombre',         650, '🏆'),
  ('ins_diamante',    'insignia', 'Diamante',          'Insignia 💎 junto a tu nombre',         700, '💎'),
  ('ins_dragon',      'insignia', 'Leyenda',           'Insignia 🐉 junto a tu nombre',         900, '🐉')
on conflict (code) do update set
  kind = excluded.kind, name = excluded.name, description = excluded.description,
  price = excluded.price, value = excluded.value;

-- ------------------------------------------------------------------ PERMISOS
revoke all on function public.can_see_post(uuid) from public, anon;
revoke all on function public.create_post(text, jsonb) from public, anon;
revoke all on function public.feed(int, timestamptz) from public, anon;
revoke all on function public.delete_post(uuid) from public, anon;
revoke all on function public.toggle_post_like(uuid) from public, anon;
revoke all on function public.submit_report(uuid, text, text) from public, anon;
revoke all on function public.report_post(uuid, text) from public, anon;
revoke all on function public.admin_reports() from public, anon;
revoke all on function public.admin_resolutions() from public, anon;
revoke all on function public.my_blocks() from public, anon;
revoke all on function public.submit_game_score(text, int, int, text, text[]) from public, anon;

grant execute on function public.can_see_post(uuid) to authenticated;
grant execute on function public.create_post(text, jsonb) to authenticated;
grant execute on function public.feed(int, timestamptz) to authenticated;
grant execute on function public.delete_post(uuid) to authenticated;
grant execute on function public.toggle_post_like(uuid) to authenticated;
grant execute on function public.submit_report(uuid, text, text) to authenticated;
grant execute on function public.report_post(uuid, text) to authenticated;
grant execute on function public.admin_reports() to authenticated;
grant execute on function public.admin_resolutions() to authenticated;
grant execute on function public.my_blocks() to authenticated;
grant execute on function public.submit_game_score(text, int, int, text, text[]) to authenticated;
grant execute on function public.block_user(uuid, text) to authenticated;
grant execute on function public.unblock_user(uuid) to authenticated;
