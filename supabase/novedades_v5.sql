-- =============================================================================
-- NOVEDADES V5 — widget de la pantalla principal: canciones que te mandaron.
-- Ejecútalo UNA vez en el SQL Editor (se puede repetir).
-- =============================================================================

-- Últimas canciones que otras personas te mandaron por chat (últimos 14 días).
create or replace function public.received_songs(p_limit int default 3) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(t.x order by t.at desc), '[]'::jsonb)
  from (
    select m.sent_at as at,
           jsonb_build_object(
             'title', sg.title, 'artist', ar.name, 'id', sg.external_id,
             'cover', sg.cover_url, 'from', pr.name, 'from_id', m.sender_id,
             'sent_at', m.sent_at) as x
    from messages m
    join songs sg on sg.id = m.song_id
    join artists ar on ar.id = sg.artist_id
    join profiles pr on pr.id = m.sender_id
    where m.sender_id <> auth.uid()
      and can_access_conversation(m.conversation_id)
      and m.sent_at > now() - interval '14 days'
      and m.sent_at > coalesce((select max(cl.cleared_at) from conversation_clears cl
                                where cl.conversation_id = m.conversation_id
                                  and cl.user_id = auth.uid()), '-infinity'::timestamptz)
      and not is_blocked_between(auth.uid(), m.sender_id)
    order by m.sent_at desc
    limit least(greatest(coalesce(p_limit, 3), 1), 10)) t;
$$;

revoke all on function public.received_songs(int) from public, anon;
grant execute on function public.received_songs(int) to authenticated;
