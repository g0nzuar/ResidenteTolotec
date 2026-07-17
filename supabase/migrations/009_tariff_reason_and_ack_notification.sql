-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260627140307.
-- 1) tariff_history necesita una nota/motivo del cambio (audit trail para la asamblea).
alter table public.tariff_history add column if not exists reason text;

-- 2) El acuse de recibo (vecino) debe notificar al tesorero que lo emitió.
--    Un vecino no puede insertar notificaciones para otro usuario (RLS notifications_own),
--    así que la notificación se crea server-side con un trigger SECURITY DEFINER cuando
--    el recibo pasa de no-acusado a acusado.
create or replace function public.notify_receipt_acknowledged()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $$
begin
  if new.acknowledged_at is not null and old.acknowledged_at is null then
    insert into public.notifications (user_id, type, title, description, data)
    values (
      new.issued_by_admin_id,
      'receipt_acknowledged',
      'Recibo confirmado',
      'Un vecino confirmó la recepción de su recibo.',
      jsonb_build_object('receipt_id', new.receipt_id)
    );
  end if;
  return new;
end;
$$;

drop trigger if exists trg_receipt_acknowledged on public.receipts;
create trigger trg_receipt_acknowledged
  after update on public.receipts
  for each row execute function public.notify_receipt_acknowledged();
