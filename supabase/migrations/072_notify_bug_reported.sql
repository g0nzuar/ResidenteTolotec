-- Notifica a TODOS los superusuarios cuando se reporta un bug, reutilizando
-- notify_super_users() (ya existe desde la migración 033). Separada de 071
-- porque el valor 'bug_reported' del enum se agregó ahí mismo (no se puede
-- usar en la misma transacción que lo crea).

create or replace function public.notify_bug_reported()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform public.notify_super_users(
    'bug_reported',
    'Nuevo reporte de error',
    left(new.description, 140),
    jsonb_build_object('bug_report_id', new.bug_report_id)
  );
  return new;
end; $$;

drop trigger if exists trg_bug_reported on public.bug_reports;
create trigger trg_bug_reported
  after insert on public.bug_reports
  for each row execute function public.notify_bug_reported();

revoke execute on function public.notify_bug_reported() from public, anon, authenticated;
