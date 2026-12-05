-- =============================================================================
-- ARREGLAR "42P10: there is no unique or exclusion constraint matching the
-- ON CONFLICT specification".
--
-- Pasa cuando las tablas se crearon con una versión vieja del esquema y les
-- falta la regla de "no repetir" (por ejemplo: dos artistas con el mismo
-- nombre). Sin esa regla fallan: ♥ en Explorar, mandar canciones por chat,
-- sincronizar Last.fm y "Llenar mi perfil".
--
-- Qué hace (es seguro correrlo varias veces):
--   1. Si hay géneros, artistas o canciones repetidos, los junta en uno solo
--      (mueve sus favoritos, mensajes, escuchas, etc. al que se queda).
--   2. Agrega las reglas de "no repetir" que falten.
-- Después vuelve a correr: musica_real.sql, juegos_amigos.sql y lastfm.sql.
-- =============================================================================

-- Mueve todo lo que apunta a la fila [dup] para que apunte a [keep] y borra
-- [dup]. Si al moverla ya existía la misma fila con [keep], la repetida se borra.
create or replace function public.spectrum_merge_row(p_table regclass, dup bigint, keep bigint)
returns void language plpgsql as $$
declare fk record; r record;
begin
  for fk in
    select c.conrelid::regclass as rel, a.attname as col
    from pg_constraint c
    join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
    where c.contype = 'f' and c.confrelid = p_table and array_length(c.conkey, 1) = 1
  loop
    for r in execute format('select ctid from %s where %I = $1', fk.rel, fk.col) using dup loop
      begin
        execute format('update %s set %I = $1 where ctid = $2', fk.rel, fk.col) using keep, r.ctid;
      exception when unique_violation then
        execute format('delete from %s where ctid = $1', fk.rel) using r.ctid;
      end;
    end loop;
  end loop;
  execute format('delete from %s where id = $1', p_table) using dup;
end $$;

-- ¿Ya hay una regla única exactamente sobre estas columnas?
create or replace function public.spectrum_has_unique(p_table regclass, p_cols text[])
returns boolean language sql stable as $$
  select exists (
    select 1 from pg_index i
    where i.indrelid = p_table and i.indisunique and i.indpred is null
      and (select array_agg(a.attname::text order by a.attname)
             from pg_attribute a
            where a.attrelid = i.indrelid and a.attnum = any (i.indkey))
          = (select array_agg(c order by c) from unnest(p_cols) c));
$$;

do $$
declare d record;
begin
  -- 1. Juntar repetidos (primero géneros y artistas, luego canciones).
  for d in
    select g.id as dup, k.keep from public.genres g
    join (select name, min(id) keep from public.genres group by name having count(*) > 1) k
      on k.name = g.name
    where g.id <> k.keep
  loop
    perform public.spectrum_merge_row('public.genres', d.dup, d.keep);
  end loop;

  for d in
    select a.id as dup, k.keep from public.artists a
    join (select name, min(id) keep from public.artists group by name having count(*) > 1) k
      on k.name = a.name
    where a.id <> k.keep
  loop
    perform public.spectrum_merge_row('public.artists', d.dup, d.keep);
  end loop;

  for d in
    select s.id as dup, k.keep from public.songs s
    join (select title, artist_id, min(id) keep from public.songs
          group by title, artist_id having count(*) > 1) k
      on k.title = s.title and k.artist_id = s.artist_id
    where s.id <> k.keep
  loop
    perform public.spectrum_merge_row('public.songs', d.dup, d.keep);
  end loop;

  -- 2. Reglas de "no repetir" que usa la app.
  if not public.spectrum_has_unique('public.genres', array['name']) then
    raise notice 'Agregando regla única: genres(name)';
    create unique index genres_name_unique on public.genres (name);
  end if;
  if not public.spectrum_has_unique('public.artists', array['name']) then
    raise notice 'Agregando regla única: artists(name)';
    create unique index artists_name_unique on public.artists (name);
  end if;
  if not public.spectrum_has_unique('public.songs', array['title', 'artist_id']) then
    raise notice 'Agregando regla única: songs(title, artist_id)';
    create unique index songs_title_artist_unique on public.songs (title, artist_id);
  end if;

  -- Tablas de escuchas (si existen de una versión anterior sin llave).
  if to_regclass('public.listens') is not null
     and not public.spectrum_has_unique('public.listens', array['user_id', 'song_id']) then
    raise notice 'Agregando regla única: listens(user_id, song_id)';
    delete from public.listens a using public.listens b
     where a.user_id = b.user_id and a.song_id = b.song_id and a.ctid > b.ctid;
    create unique index listens_user_song_unique on public.listens (user_id, song_id);
  end if;
  if to_regclass('public.listened_artists') is not null
     and not public.spectrum_has_unique('public.listened_artists', array['user_id', 'artist_id']) then
    raise notice 'Agregando regla única: listened_artists(user_id, artist_id)';
    delete from public.listened_artists a using public.listened_artists b
     where a.user_id = b.user_id and a.artist_id = b.artist_id and a.ctid > b.ctid;
    create unique index listened_artists_user_artist_unique
      on public.listened_artists (user_id, artist_id);
  end if;
end $$;

drop function public.spectrum_merge_row(regclass, bigint, bigint);
drop function public.spectrum_has_unique(regclass, text[]);
