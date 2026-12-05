-- =============================================================================
-- CAMBIO DE LAST.FM A LISTENBRAINZ.
--
-- Last.fm cambió sus términos, así que ahora se usa ListenBrainz (gratis, sin
-- clave). Las tablas y funciones se quedan igual (lastfm_links, sync_lastfm,
-- listens...) para no tocar nada de lo ya creado; solo cambia de dónde vienen
-- los datos. Ejecútalo una vez en el SQL Editor de Supabase. Es repetible.
--
-- Los usuarios de ListenBrainz (de MusicBrainz) pueden llevar espacios y más
-- símbolos que los de Last.fm, por eso se relaja la restricción del nombre.
-- =============================================================================
alter table public.lastfm_links drop constraint if exists lastfm_links_username_check;
alter table public.lastfm_links add constraint lastfm_links_username_check
  check (char_length(username) between 2 and 64 and username !~ '[[:cntrl:]]');

-- Las cuentas que ya estaban conectadas con Last.fm no existen igual en
-- ListenBrainz: se desvinculan para que cada persona conecte la suya.
-- (Descomenta si quieres limpiar los vínculos anteriores.)
-- delete from public.lastfm_links;
