-- =============================================================================
-- PROGRAMAR LA REVISIÓN CADA MINUTO (la última pieza).
--
-- NO subas este archivo a GitHub con tus datos reales: lleva un secreto.
-- Antes de ejecutarlo cambia las dos cosas marcadas con  <<< CAMBIAR >>>
-- =============================================================================
create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;

-- Si ya estaba programado, se reemplaza.
select cron.unschedule(jobid) from cron.job where jobname = 'poll-lastfm';

select cron.schedule(
  'poll-lastfm',
  '* * * * *',
  $$
  select net.http_post(
    url     := 'https://zdusfqwrxttzrmvpfqnl.supabase.co/functions/v1/poll-lastfm',   -- <<< CAMBIAR >>>
    headers := jsonb_build_object(
                 'Content-Type', 'application/json',
                 'x-cron-secret', 'e97e305c3c0d5dee5c650fbe6f3f11d15ac8680616bc5ef5c6ea300166e05b2f'),                     -- <<< CAMBIAR >>>
    body    := '{}'::jsonb,
    timeout_milliseconds := 50000
  );
  $$
);

-- Para ver si corre:   select * from cron.job_run_details order by start_time desc limit 5;
-- Para apagarlo:       select cron.unschedule('poll-lastfm');
