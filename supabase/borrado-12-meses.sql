-- ─────────────────────────────────────────────────────────────
--  Borrado automático de pedidos con más de 12 meses (Chicotín)
--  Cumple lo que dice legal.html: "Los pedidos se guardan 12 meses
--  y después se borran". Si cambias el plazo, cámbialo en los dos sitios.
--
--  Pégalo entero en Supabase → SQL Editor → Run. Se puede ejecutar
--  varias veces sin problema (no duplica la tarea).
--  Requiere haber ejecutado antes esquema.sql.
-- ─────────────────────────────────────────────────────────────

-- 1) Función que borra los pedidos antiguos y devuelve cuántos ha borrado.
--    Solo la puede ejecutar el propio servidor (ni la web ni el panel).
create or replace function public.borrar_pedidos_antiguos() returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  delete from pedidos where created_at < now() - interval '12 months';
  get diagnostics n = row_count;
  return n;
end $$;
revoke all on function public.borrar_pedidos_antiguos() from public, anon, authenticated;

-- 2) Programador de tareas de Supabase (pg_cron).
create extension if not exists pg_cron with schema pg_catalog;
grant usage on schema cron to postgres;

-- 3) Tarea diaria a las 04:30 UTC (5:30 en invierno, 6:30 en verano), con el local cerrado.
--    Si ya existe una tarea con este nombre, se actualiza en vez de duplicarse.
select cron.schedule(
  'chicotin-borrar-pedidos-12-meses',
  '30 4 * * *',
  $$select public.borrar_pedidos_antiguos()$$
);

-- Comprobaciones (opcional, ejecútalas sueltas):
--   select jobid, jobname, schedule, active from cron.job;                       -- la tarea existe
--   select status, return_message, start_time from cron.job_run_details
--     where jobid = (select jobid from cron.job where jobname = 'chicotin-borrar-pedidos-12-meses')
--     order by start_time desc limit 5;                                          -- últimas ejecuciones
--   select public.borrar_pedidos_antiguos();                                     -- ejecutarla a mano ahora
-- Para quitarla:
--   select cron.unschedule('chicotin-borrar-pedidos-12-meses');
