-- Inquilino Tolotec — rebranding de textos que la migr. 056 no alcanzó.
-- Siguen apareciendo "comité"/"vecino" en tres triggers de notificación:
--   - notify_receipt_acknowledged  (ACTIVO: el habitante confirma un recibo)
--   - handle_join_decision / notify_join_requested (flujo de descubrimiento, hoy
--     INACTIVO en Inquilino Tolotec, pero se rebrandean por consistencia)
-- Solo cambian los textos en español humano; enums y lógica intactos.

-- Recibo confirmado -> avisa al administrador que lo emitió.
create or replace function public.notify_receipt_acknowledged()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.acknowledged_at is not null and old.acknowledged_at is null then
    insert into public.notifications (user_id, type, title, description, data)
    values (
      new.issued_by_admin_id,
      'receipt_acknowledged',
      'Recibo confirmado',
      'Un habitante confirmó la recepción de su recibo.',
      jsonb_build_object('receipt_id', new.receipt_id)
    );
  end if;
  return new;
end;
$$;

-- Decisión de solicitud de unión (descubrimiento, hoy inactivo).
create or replace function public.handle_join_decision()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status and new.status in ('approved','rejected') then
    insert into public.notifications (user_id, committee_id, type, title, description)
    values (
      new.user_id, new.committee_id,
      (case when new.status='approved' then 'join_approved' else 'join_rejected' end)::public.notification_type,
      case when new.status='approved' then 'Solicitud aprobada' else 'Solicitud rechazada' end,
      case when new.status='approved'
           then 'Ya eres habitante del inmueble. Aparecerá en tu lista.'
           else 'Tu solicitud para unirte al inmueble fue rechazada.' end
    );
    if new.status = 'approved' and not exists (
      select 1 from public.committee_members m
      where m.committee_id = new.committee_id and m.user_id = new.user_id
    ) then
      insert into public.committee_members (committee_id, user_id, name, service_number)
      select new.committee_id, new.user_id,
             coalesce(new.requester_name, u.name, 'Habitante'),
             coalesce((select max(service_number) from public.committee_members
                       where committee_id = new.committee_id), 0) + 1
      from public.users u where u.user_id = new.user_id;
    end if;
  end if;
  return new;
end; $$;

-- Solicitud de unión creada (descubrimiento, hoy inactivo).
create or replace function public.notify_join_requested()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.notifications (user_id, committee_id, type, title, description, data)
  select r.u, new.committee_id, 'join_requested', 'Solicitud para unirse',
         coalesce(new.requester_name, 'Un habitante') || ' quiere unirse a tu inmueble.',
         jsonb_build_object('request_id', new.request_id, 'user_id', new.user_id)
  from (
    select admin_id as u from public.committees where committee_id = new.committee_id
    union
    select user_id from public.committee_roles where committee_id = new.committee_id and role::text in ('admin','vocal')
  ) r where r.u is not null;
  return new;
end; $$;
