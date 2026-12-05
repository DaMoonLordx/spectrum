-- =============================================================================
-- FIX: "permission denied for table ..." (42501) desde la app
-- Supabase ya no da permisos automáticos a las tablas/funciones nuevas de
-- public. Sin GRANT, el rol `authenticated` no puede ni leer su propio perfil
-- aunque las políticas RLS sean correctas. La seguridad sigue en RLS (todas
-- las tablas la tienen activada). Es seguro ejecutarlo más de una vez.
-- =============================================================================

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
