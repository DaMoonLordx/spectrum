-- =============================================================================
-- ESCUCHANDO CON LA APP CERRADA: el servidor revisa Last.fm cada minuto.
--
-- Ejecuta este archivo DESPUÉS de escuchando.sql. Es repetible.
-- Estas funciones solo las puede llamar la Edge Function `poll-lastfm`
-- (con la clave de servicio): ninguna persona puede usarlas desde la app.
-- =============================================================================

alter table public.lastfm_links add column if not exists last_poll timestamptz;

-- A quién revisar: personas con Last.fm conectado que permiten mostrar lo que
-- escuchan (a quien lo apagó no se le revisa nada). Las más atrasadas primero.
create or replace function public.listening_poll_targets(p_limit int default 100)
returns table (user_id uuid, username text)
language sql stable security definer set search_path = public as $$
  select l.user_id, l.username
  from lastfm_links l
  join profiles p on p.id = l.user_id and p.is_active
  join user_settings s on s.user_id = l.user_id and s.share_listening
  order by coalesce(l.last_poll, 'epoch'::timestamptz)
  limit greatest(1, least(p_limit, 300));
$$;

-- Aplica lo que encontró Last.fm para una persona.
--   p_now:    la canción que suena (SharedSong.toJson) o null si no suena nada.
--   p_tracks: [{title, artist, cover, played_at (segundos epoch)}]
create or replace function public.apply_listening(p_user uuid, p_now jsonb, p_tracks jsonb)
returns void language plpgsql security definer set search_path = public as $$
declare
  j jsonb; sid bigint; t timestamptz;
begin
  update lastfm_links set last_poll = now() where user_id = p_user;
  if not exists (select 1 from lastfm_links where user_id = p_user) then return; end if;
  -- Si la persona apagó "mostrar lo que escucho", no se guarda nada.
  if not coalesce((select share_listening from user_settings where user_id = p_user), true) then
    delete from now_playing where user_id = p_user;
    return;
  end if;

  if p_now is null or p_now = 'null'::jsonb then
    delete from now_playing where user_id = p_user;
  else
    sid := upsert_song(p_now);
    if sid is not null then
      insert into now_playing (user_id, song_id) values (p_user, sid)
      on conflict (user_id) do update set
        started_at = case when now_playing.song_id = excluded.song_id
                           and now_playing.updated_at > now() - interval '10 minutes'
                          then now_playing.started_at else now() end,
        song_id    = excluded.song_id,
        updated_at = now();
    end if;
  end if;

  for j in select value from jsonb_array_elements(coalesce(p_tracks, '[]'::jsonb)) limit 20 loop
    t := to_timestamp((j ->> 'played_at')::bigint);
    continue when t is null or t > now() + interval '5 minutes' or t < now() - interval '90 days';
    sid := upsert_song(j);
    continue when sid is null;
    insert into listen_history (user_id, song_id, played_at) values (p_user, sid, t)
    on conflict do nothing;
  end loop;
end $$;

-- Marca como revisada a alguien cuyo Last.fm falló (perfil oculto, usuario
-- borrado...), para que no bloquee la fila de los demás.
create or replace function public.mark_listening_polled(p_user uuid)
returns void language sql security definer set search_path = public as $$
  update lastfm_links set last_poll = now() where user_id = p_user;
$$;

revoke all on function public.listening_poll_targets(int) from public, anon, authenticated;
revoke all on function public.apply_listening(uuid, jsonb, jsonb) from public, anon, authenticated;
revoke all on function public.mark_listening_polled(uuid) from public, anon, authenticated;
grant execute on function public.listening_poll_targets(int) to service_role;
grant execute on function public.apply_listening(uuid, jsonb, jsonb) to service_role;
grant execute on function public.mark_listening_polled(uuid) to service_role;
