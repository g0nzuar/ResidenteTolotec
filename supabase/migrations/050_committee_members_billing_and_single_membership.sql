-- Inquilino Tolotec — Fase 1(b), delta de dominio.
-- Cuota de renta POR HABITANTE (ya no a nivel inmueble). Se fija al alta: monto +
-- periodicidad + primer vencimiento (`next_due_date`, el "día/fecha de pago"), y una
-- fecha de fin opcional (fin de contrato -> dejan de generarse recordatorios). El
-- sistema calcula los vencimientos siguientes al registrar pagos (ver migr. 055).
alter table public.committee_members
  add column if not exists billing_amount    numeric(10,2),
  add column if not exists billing_frequency public.billing_frequency,
  add column if not exists next_due_date     date,
  add column if not exists billing_end_date  date;

comment on column public.committee_members.billing_amount    is 'Monto de la cuota de renta de este habitante.';
comment on column public.committee_members.billing_frequency is 'Periodicidad de la cuota (7 valores del enum billing_frequency).';
comment on column public.committee_members.next_due_date     is 'Próximo vencimiento. Se recorre un periodo al registrar un pago.';
comment on column public.committee_members.billing_end_date  is 'Fin de contrato opcional: tras esta fecha no se generan recordatorios.';

-- Decisión de producto: UNA cuenta de habitante = UN inmueble. Índice único PARCIAL
-- (ignora las fichas del padrón sin cuenta, que tienen user_id NULL).
create unique index if not exists uq_committee_members_user
  on public.committee_members (user_id)
  where user_id is not null;

-- La autovinculación por correo del signup enlazaba TODAS las fichas que coincidieran
-- por email; con el índice único de arriba eso rompería el alta si el correo estuviera
-- en dos inmuebles. Se reescribe para enlazar UNA sola ficha (la más antigua),
-- respetando "una cuenta = un inmueble". Reemplaza la versión de las migr. 013/016.
create or replace function public.handle_new_user()
returns trigger
language plpgsql security definer set search_path to 'public'
as $$
declare
  v_member    uuid;
  v_committee uuid;
  v_role      user_role;
begin
  -- Autovinculación por correo: toma la primera ficha del padrón SIN cuenta.
  if new.email is not null then
    select member_id, committee_id into v_member, v_committee
    from public.committee_members
    where lower(email) = lower(new.email) and user_id is null
    order by date_joined nulls last, member_id
    limit 1;
  end if;

  if v_member is not null then
    v_role := 'member';
  else
    v_role := coalesce((new.raw_user_meta_data->>'role_default')::user_role, 'admin');
  end if;

  insert into public.users (user_id, name, email, role_default, active_committee_id)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'name', ''),
    new.email,
    v_role,
    v_committee
  )
  on conflict (user_id) do nothing;

  if v_member is not null then
    update public.committee_members set user_id = new.id where member_id = v_member;
  end if;

  return new;
end;
$$;
