-- =============================================================================
-- Administración de usuarios desde la app (panel de administración).
-- Ejecuta este archivo UNA vez en el SQL Editor de Supabase.
-- =============================================================================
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
