-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629042159.
-- ============================================================================
-- Notificaciones para TODOS los eventos. Cada función inserta en notifications
-- (lo que a su vez dispara trg_notify_push para el push FCM). SECURITY DEFINER
-- para poder insertar saltando RLS (igual que los triggers existentes).
-- ============================================================================

-- 1) Pago registrado -> avisa al vecino (si tiene cuenta). Cubre "recibo enviado".
create or replace function public.notify_payment_received()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_user uuid;
begin
  select user_id into v_user from committee_members where member_id = new.member_id;
  if v_user is not null then
    insert into notifications (user_id, committee_id, type, title, description, data)
    values (v_user, new.committee_id, 'payment_received', 'Pago registrado',
      'Se registró tu pago de $' || trim(to_char(round(new.amount), 'FM999999990')) ||
        '. Toca para ver tu recibo.',
      jsonb_build_object('payment_id', new.payment_id, 'member_id', new.member_id));
  end if;
  return new;
end; $$;

-- 2) Pago anulado -> avisa al vecino.
create or replace function public.notify_payment_cancelled()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_user uuid;
begin
  if new.is_cancelled and not coalesce(old.is_cancelled, false) then
    select user_id into v_user from committee_members where member_id = new.member_id;
    if v_user is not null then
      insert into notifications (user_id, committee_id, type, title, description, data)
      values (v_user, new.committee_id, 'payment_cancelled', 'Pago anulado',
        coalesce('Se anuló un pago. Motivo: ' || new.cancellation_reason, 'Se anuló un pago.'),
        jsonb_build_object('payment_id', new.payment_id, 'member_id', new.member_id));
    end if;
  end if;
  return new;
end; $$;

-- 3) Anomalía atendida -> avisa al vecino que la reportó.
create or replace function public.notify_anomaly_attended()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_user uuid;
begin
  if new.attended_at is not null and old.attended_at is null then
    v_user := new.created_by_id;
    if v_user is null then
      select user_id into v_user from committee_members where member_id = new.member_id;
    end if;
    if v_user is not null then
      insert into notifications (user_id, committee_id, type, title, description, data)
      values (v_user, new.committee_id, 'anomaly_attended', 'Reporte atendido',
        'Tu reporte fue atendido. ¡Gracias por avisar!',
        jsonb_build_object('anomaly_id', new.anomaly_id));
    end if;
  end if;
  return new;
end; $$;

-- 4) Aviso leído -> avisa al tesorero/vocal que lo creó (no a sí mismo).
create or replace function public.notify_announcement_read()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_creator uuid; v_title text; v_reader text;
begin
  select created_by_id, title into v_creator, v_title
    from announcements where announcement_id = new.announcement_id;
  if v_creator is not null and v_creator <> new.user_id then
    select coalesce(name, 'Un vecino') into v_reader from users where user_id = new.user_id;
    insert into notifications (user_id, committee_id, type, title, description, data)
    values (v_creator, new.committee_id, 'announcement_read', 'Aviso leído',
      coalesce(v_reader, 'Un vecino') || ' vio: ' || coalesce(v_title, 'tu aviso'),
      jsonb_build_object('announcement_id', new.announcement_id, 'reader_id', new.user_id));
  end if;
  return new;
end; $$;

-- 5) Cambio de tarifa -> avisa a todos los vecinos del comité (con cuenta).
create or replace function public.notify_tariff_changed()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into notifications (user_id, committee_id, type, title, description, data)
  select cm.user_id, new.committee_id, 'tariff_changed', 'Cambió la cuota',
    'La cuota cambió a $' || trim(to_char(round(new.new_amount), 'FM999999990')) || '.',
    jsonb_build_object('tariff_history_id', new.tariff_history_id)
  from committee_members cm
  where cm.committee_id = new.committee_id and cm.user_id is not null;
  return new;
end; $$;

-- Triggers
drop trigger if exists trg_payment_received on public.payments;
create trigger trg_payment_received after insert on public.payments
  for each row execute function public.notify_payment_received();

drop trigger if exists trg_payment_cancelled on public.payments;
create trigger trg_payment_cancelled after update on public.payments
  for each row execute function public.notify_payment_cancelled();

drop trigger if exists trg_anomaly_attended on public.anomaly_reports;
create trigger trg_anomaly_attended after update on public.anomaly_reports
  for each row execute function public.notify_anomaly_attended();

drop trigger if exists trg_announcement_read on public.announcement_reads;
create trigger trg_announcement_read after insert on public.announcement_reads
  for each row execute function public.notify_announcement_read();

drop trigger if exists trg_tariff_changed on public.tariff_history;
create trigger trg_tariff_changed after insert on public.tariff_history
  for each row execute function public.notify_tariff_changed();

-- Seguridad: nadie llama estas funciones directo.
revoke all on function public.notify_payment_received() from public, anon, authenticated;
revoke all on function public.notify_payment_cancelled() from public, anon, authenticated;
revoke all on function public.notify_anomaly_attended() from public, anon, authenticated;
revoke all on function public.notify_announcement_read() from public, anon, authenticated;
revoke all on function public.notify_tariff_changed() from public, anon, authenticated;
