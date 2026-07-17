-- Residente Tolotec — concepto libre en pagos y "Pago único".
-- Un pago único (depósito, penalización, cuota extra) NO recorre el próximo
-- vencimiento de renta del residente; la app tampoco le baja el adeudo.
alter table public.payments add column if not exists concept text;
alter table public.payments add column if not exists is_one_off boolean not null default false;

-- El trigger que recorre next_due_date al registrar pago ahora ignora pagos únicos.
create or replace function public.advance_next_due_date()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_freq public.billing_frequency; v_due date;
begin
  -- PAGO ÚNICO: no toca el ciclo de renta.
  if new.is_one_off then
    return new;
  end if;
  select billing_frequency, next_due_date into v_freq, v_due
  from committee_members where member_id = new.member_id;

  if v_freq is not null and v_due is not null then
    update committee_members
      set next_due_date = public.add_billing_period(v_due, v_freq)
      where member_id = new.member_id;
  end if;
  return new;
end; $$;
revoke all on function public.advance_next_due_date() from public, anon, authenticated;

-- La notificación al residente incluye el concepto cuando existe.
create or replace function public.notify_payment_received()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_user uuid;
begin
  select user_id into v_user from committee_members where member_id = new.member_id;
  if v_user is not null then
    insert into notifications (user_id, committee_id, type, title, description, data)
    values (v_user, new.committee_id, 'payment_received', 'Pago registrado',
      'Se registró tu pago de $' || trim(to_char(round(new.amount), 'FM999999990')) ||
        coalesce(' — ' || nullif(trim(new.concept), ''), '') ||
        '. Toca para ver tu recibo.',
      jsonb_build_object('payment_id', new.payment_id, 'member_id', new.member_id));
  end if;
  return new;
end; $$;
revoke all on function public.notify_payment_received() from public, anon, authenticated;
