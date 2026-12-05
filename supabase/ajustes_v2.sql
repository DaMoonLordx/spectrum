-- =============================================================================
-- AJUSTES v2. Ejecútalo una vez en el SQL Editor de Supabase. Es repetible.
--
-- Ahora la ciudad se elige de la lista mundial y se guarda como
-- "Ciudad, Estado, País" (hasta 120 caracteres; antes el máximo era 40).
-- =============================================================================
do $$
declare c record;
begin
  for c in
    select conname from pg_constraint
    where conrelid = 'public.music_profiles'::regclass and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%char_length(city)%'
  loop
    execute format('alter table public.music_profiles drop constraint %I', c.conname);
  end loop;
end $$;

alter table public.music_profiles drop constraint if exists music_profiles_city_len;
alter table public.music_profiles add constraint music_profiles_city_len
  check (char_length(city) <= 120);
