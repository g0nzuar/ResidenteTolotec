-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629022359.
-- ⚠️ AL APLICAR EN EL PROYECTO NUEVO: cambiar la URL hardcodeada de abajo
--    (https://nwgehorqgqshcgrjlogo.supabase.co) por la del proyecto nuevo.
-- Al insertarse una notificación, llama (async, vía pg_net) a la Edge Function
-- send-push, que manda el push FCM al dispositivo del usuario. SECURITY DEFINER
-- para poder leer el secreto del Vault.
create or replace function public.notify_push()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, vault, net
as $$
declare
  v_secret text;
begin
  select decrypted_secret into v_secret
    from vault.decrypted_secrets where name = 'push_hook_secret';
  if v_secret is null then
    return new; -- sin secreto configurado: no-op seguro
  end if;

  perform net.http_post(
    url := 'https://nwgehorqgqshcgrjlogo.supabase.co/functions/v1/send-push',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-secret', v_secret
    ),
    body := jsonb_build_object('record', to_jsonb(new))
  );
  return new;
end;
$$;

drop trigger if exists trg_notify_push on public.notifications;
create trigger trg_notify_push
after insert on public.notifications
for each row execute function public.notify_push();

revoke all on function public.notify_push() from public, anon, authenticated;
