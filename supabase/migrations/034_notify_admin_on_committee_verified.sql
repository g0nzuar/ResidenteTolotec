-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629195658.
-- ⚠️ AL ADAPTAR: el texto 'verificado por El Agua' debe cambiar a la marca nueva.
-- Al verificar un comité, notificar también a su tesorero (admin), no solo a
-- los vecinos del padrón con cuenta (que podrían ser cero).
create or replace function public.notify_committee_verification() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' and new.is_verified = false then
    perform public.notify_super_users(
      'committee_pending', 'Comité por aprobar',
      'El comité "' || new.name || '" está pendiente de verificación.',
      jsonb_build_object('committee_id', new.committee_id));
  elsif tg_op = 'UPDATE' and new.is_verified = true and old.is_verified = false then
    -- Vecinos del padrón con cuenta.
    insert into public.notifications (user_id, type, title, description, committee_id)
    select cm.user_id, 'committee_verified', 'Comité verificado',
           'Tu comité "' || new.name || '" fue verificado por El Agua.', new.committee_id
    from public.committee_members cm
    where cm.committee_id = new.committee_id and cm.user_id is not null;
    -- El tesorero (admin), si no está ya en el padrón.
    if new.admin_id is not null and not exists (
      select 1 from public.committee_members cm2
      where cm2.committee_id = new.committee_id and cm2.user_id = new.admin_id
    ) then
      insert into public.notifications (user_id, type, title, description, committee_id)
      values (new.admin_id, 'committee_verified', 'Comité verificado',
        'Tu comité "' || new.name || '" fue verificado por El Agua.', new.committee_id);
    end if;
  end if;
  return new;
end; $$;
