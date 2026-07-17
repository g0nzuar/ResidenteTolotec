-- Inquilino Tolotec — Fase 1(b), delta de dominio.
-- Recordatorios de vencimiento de renta + avance automático del próximo vencimiento.
-- Todo server-side: insertar en `notifications` dispara `trg_notify_push` (FCM), así
-- que no hace falta tocar la Edge Function ni pg_net aquí.

-- ---------------------------------------------------------------------------
-- 1) Helper: avanzar una fecha un periodo según la periodicidad.
create or replace function public.add_billing_period(d date, freq public.billing_frequency)
returns date language sql immutable set search_path = '' as $$
  select case freq
    when 'daily'      then d + 1
    when 'weekly'     then d + 7
    when 'biweekly'   then d + 14
    when 'monthly'    then (d + interval '1 month')::date
    when 'bimonthly'  then (d + interval '2 months')::date
    when 'quarterly'  then (d + interval '3 months')::date
    when 'semiannual' then (d + interval '6 months')::date
    when 'annual'     then (d + interval '1 year')::date
    else d
  end
$$;
revoke all on function public.add_billing_period(date, public.billing_frequency) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2) Al registrar un pago, recorrer el próximo vencimiento un periodo hacia adelante.
create or replace function public.advance_next_due_date()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_freq public.billing_frequency; v_due date;
begin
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

drop trigger if exists trg_advance_next_due on public.payments;
create trigger trg_advance_next_due after insert on public.payments
  for each row execute function public.advance_next_due_date();

-- ---------------------------------------------------------------------------
-- 3) Encolar recordatorios del día. Notifica a Habitante (con cuenta) y Administrador.
--    Diaria: aviso el mismo día. Otras: "X días antes" (global del admin) y el día.
--    Se detiene si el habitante está inactivo o pasó `billing_end_date`.
--    Idempotente: no duplica si ya se insertó ese tipo para esa ficha hoy.
create or replace function public.enqueue_payment_reminders()
returns integer language plpgsql security definer set search_path = public as $$
declare
  r        record;
  v_type   notification_type;
  v_amount text;
  v_when   text;
  v_count  int := 0;
begin
  for r in
    select cm.member_id, cm.committee_id, cm.user_id, cm.name,
           cm.billing_amount, cm.billing_frequency, cm.next_due_date,
           c.admin_id, coalesce(u.reminder_days_before, 3) as reminder_days
    from committee_members cm
    join committees c on c.committee_id = cm.committee_id
    left join users u on u.user_id = c.admin_id
    where cm.status <> 'inactive'
      and cm.billing_amount is not null
      and cm.billing_frequency is not null
      and cm.next_due_date is not null
      and (cm.billing_end_date is null or cm.next_due_date <= cm.billing_end_date)
  loop
    if r.next_due_date = current_date then
      v_type := 'payment_due_today';
    elsif r.billing_frequency <> 'daily'
          and r.reminder_days > 0
          and r.next_due_date - r.reminder_days = current_date then
      v_type := 'payment_due_soon';
    else
      continue;  -- hoy no toca aviso para esta ficha
    end if;

    v_amount := trim(to_char(round(r.billing_amount), 'FM999999990'));
    v_when   := to_char(r.next_due_date, 'DD/MM/YYYY');

    -- Habitante (si tiene cuenta)
    if r.user_id is not null then
      insert into notifications (user_id, committee_id, type, title, description, data)
      select r.user_id, r.committee_id, v_type,
        case when v_type = 'payment_due_today' then 'Hoy vence tu renta' else 'Tu renta está por vencer' end,
        case when v_type = 'payment_due_today'
             then 'Hoy vence tu renta de $' || v_amount || '. Págala con tu administrador.'
             else 'Tu renta de $' || v_amount || ' vence el ' || v_when || '.' end,
        jsonb_build_object('member_id', r.member_id, 'due_date', r.next_due_date)
      where not exists (
        select 1 from notifications n
        where n.user_id = r.user_id and n.type = v_type
          and (n.data->>'member_id') = r.member_id::text
          and n.created_at::date = current_date);
      if found then v_count := v_count + 1; end if;
    end if;

    -- Administrador del inmueble
    if r.admin_id is not null then
      insert into notifications (user_id, committee_id, type, title, description, data)
      select r.admin_id, r.committee_id, v_type,
        case when v_type = 'payment_due_today' then 'Renta vence hoy' else 'Renta por vencer' end,
        case when v_type = 'payment_due_today'
             then 'Hoy vence la renta de ' || coalesce(r.name, 'un habitante') || ' ($' || v_amount || ').'
             else 'La renta de ' || coalesce(r.name, 'un habitante') || ' ($' || v_amount || ') vence el ' || v_when || '.' end,
        jsonb_build_object('member_id', r.member_id, 'due_date', r.next_due_date)
      where not exists (
        select 1 from notifications n
        where n.user_id = r.admin_id and n.type = v_type
          and (n.data->>'member_id') = r.member_id::text
          and n.created_at::date = current_date);
      if found then v_count := v_count + 1; end if;
    end if;
  end loop;

  return v_count;
end; $$;
revoke all on function public.enqueue_payment_reminders() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 4) pg_cron: correr los recordatorios una vez al día (14:00 UTC ≈ 08:00 en México).
create extension if not exists pg_cron;

select cron.schedule(
  'payment-reminders-daily',
  '0 14 * * *',
  $job$ select public.enqueue_payment_reminders(); $job$
);
