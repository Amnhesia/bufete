-- Recordatorios diarios por correo: pg_cron llama cada mañana a la función
-- `recordatorios`. La URL del proyecto y el secreto compartido se guardan en
-- Vault (ver README):
--
--   select vault.create_secret('https://<proyecto>.supabase.co', 'project_url');
--   select vault.create_secret('<cadena aleatoria larga>', 'cron_secret');

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;

create function public.lanzar_recordatorios() returns void
language plpgsql security definer set search_path = '' as $$
declare
  url text;
  secreto text;
begin
  select decrypted_secret into url from vault.decrypted_secrets where name = 'project_url';
  select decrypted_secret into secreto from vault.decrypted_secrets where name = 'cron_secret';
  if url is null or secreto is null then
    raise warning 'Faltan project_url o cron_secret en Vault: no se envían recordatorios';
    return;
  end if;
  perform net.http_post(
    url := url || '/functions/v1/recordatorios',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-cron-secret', secreto),
    body := '{}'::jsonb,
    timeout_milliseconds := 60000
  );
end;
$$;

revoke execute on function public.lanzar_recordatorios() from public, anon, authenticated;

-- 05:30 UTC: las 6:30 en invierno y las 7:30 en verano en la península.
select cron.schedule('recordatorios-diarios', '30 5 * * *', 'select public.lanzar_recordatorios()');
