-- Inquilino Tolotec — inhabilitar administrador y CONGELAR sus inmuebles.
--
-- El super usuario puede suspender a un administrador (users.suspended_at). Al
-- quedar suspendido, TODO su mundo pasa a SOLO LECTURA (como fin de prueba
-- gratuita): ni el admin, ni sus auxiliares, ni sus habitantes pueden registrar
-- nada nuevo en sus inmuebles; las consultas (SELECT) siguen abiertas. Se avisa
-- al admin al suspender y al reactivar (campana + push). Reversible.
--
-- Fuente de verdad = users.suspended_at del ADMINISTRADOR dueño del inmueble.
-- Enforcement autoritativo = RLS (esta migración). La app además muestra
-- banners de solo lectura para no sorprender con errores.

-- ---------------------------------------------------------------------------
-- 1) Columna y guarda anti-manipulación.
alter table public.users add column if not exists suspended_at timestamptz;

-- Un usuario NO super no puede tocar su propio suspended_at (ni auto-reactivarse).
create or replace function public.protect_user_columns()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if public.is_super_user() then
    return new; -- el super puede cambiar todo (aprobar INE, rol, suspender, etc.)
  end if;

  new.is_super_user     := old.is_super_user;
  new.role_default      := old.role_default;
  new.ine_reviewed_by   := old.ine_reviewed_by;
  new.ine_reviewed_at   := old.ine_reviewed_at;
  new.ine_reject_reason := old.ine_reject_reason;
  new.suspended_at      := old.suspended_at; -- solo el super suspende/reactiva

  if old.ine_status = 'approved' then
    new.ine_front_path := old.ine_front_path;
    new.ine_back_path  := old.ine_back_path;
    new.ine_status     := old.ine_status;
  else
    if new.ine_status not in ('none', 'pending') then
      new.ine_status := old.ine_status;
    end if;
  end if;

  return new;
end; $$;
revoke execute on function public.protect_user_columns() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2) Helpers. `am_suspended()` = el que llama está suspendido (sin argumento,
-- InitPlan). `committee_frozen(cid)` = el ADMIN dueño del inmueble está suspendido
-- (por fila, como is_committee_staff).
create or replace function public.am_suspended()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select suspended_at is not null from public.users where user_id = auth.uid()), false);
$$;
revoke execute on function public.am_suspended() from public, anon;
grant execute on function public.am_suspended() to authenticated;

create or replace function public.committee_frozen(cid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.committees c
    join public.users u on u.user_id = c.admin_id
    where c.committee_id = cid and u.suspended_at is not null
  );
$$;
revoke execute on function public.committee_frozen(uuid) from public, anon;
grant execute on function public.committee_frozen(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 3) Escrituras con candado de congelamiento (además de la identidad). La rama
-- del super NUNCA se congela. Los SELECT quedan intactos (solo lectura).

-- committees: el admin no suspendido escribe sus inmuebles.
drop policy if exists committees_admin_insert on public.committees;
create policy committees_admin_insert on public.committees for insert to authenticated
  with check (((admin_id = (select auth.uid())) and not (select public.am_suspended())) or (select public.is_super_user()));
drop policy if exists committees_admin_update on public.committees;
create policy committees_admin_update on public.committees for update to authenticated
  using (((admin_id = (select auth.uid())) and not (select public.am_suspended())) or (select public.is_super_user()))
  with check (((admin_id = (select auth.uid())) and not (select public.am_suspended())) or (select public.is_super_user()));

-- committee_members
drop policy if exists members_staff_insert on public.committee_members;
create policy members_staff_insert on public.committee_members for insert to authenticated
  with check ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));
drop policy if exists members_staff_update on public.committee_members;
create policy members_staff_update on public.committee_members for update to authenticated
  using ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()))
  with check ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));
drop policy if exists members_staff_delete on public.committee_members;
create policy members_staff_delete on public.committee_members for delete to authenticated
  using ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));

-- payments
drop policy if exists payments_insert on public.payments;
create policy payments_insert on public.payments for insert to authenticated
  with check ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));
drop policy if exists payments_update on public.payments;
create policy payments_update on public.payments for update to authenticated
  using ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()))
  with check ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));
drop policy if exists payments_delete on public.payments;
create policy payments_delete on public.payments for delete to authenticated
  using ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));

-- receipts (la rama del acuse del habitante NO se congela: es parte de consultar)
drop policy if exists receipts_insert on public.receipts;
create policy receipts_insert on public.receipts for insert to authenticated
  with check ((public.is_committee_admin(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));
drop policy if exists receipts_update on public.receipts;
create policy receipts_update on public.receipts for update to authenticated
  using (
    (public.is_committee_admin(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user())
    or exists (select 1 from public.committee_members m where m.member_id = receipts.member_id and m.user_id = (select auth.uid())))
  with check (
    (public.is_committee_admin(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user())
    or exists (select 1 from public.committee_members m where m.member_id = receipts.member_id and m.user_id = (select auth.uid())));
drop policy if exists receipts_delete on public.receipts;
create policy receipts_delete on public.receipts for delete to authenticated
  using ((public.is_committee_admin(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));

-- expenses
drop policy if exists expenses_admin on public.expenses;
create policy expenses_admin on public.expenses for all to authenticated
  using ((public.is_committee_admin(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()))
  with check ((public.is_committee_admin(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));

-- announcements
drop policy if exists announcements_insert on public.announcements;
create policy announcements_insert on public.announcements for insert to authenticated
  with check ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));
drop policy if exists announcements_update on public.announcements;
create policy announcements_update on public.announcements for update to authenticated
  using ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()))
  with check ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));
drop policy if exists announcements_delete on public.announcements;
create policy announcements_delete on public.announcements for delete to authenticated
  using ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));

-- meetings
drop policy if exists meetings_staff_insert on public.meetings;
create policy meetings_staff_insert on public.meetings for insert to authenticated
  with check ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));
drop policy if exists meetings_staff_update on public.meetings;
create policy meetings_staff_update on public.meetings for update to authenticated
  using ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()))
  with check ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));
drop policy if exists meetings_staff_delete on public.meetings;
create policy meetings_staff_delete on public.meetings for delete to authenticated
  using ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));

-- meeting_attendance
drop policy if exists attendance_staff on public.meeting_attendance;
create policy attendance_staff on public.meeting_attendance for all to authenticated
  using (exists (select 1 from public.meetings m where m.meeting_id = meeting_attendance.meeting_id
                 and ((public.is_committee_staff(m.committee_id) and not public.committee_frozen(m.committee_id)) or (select public.is_super_user()))))
  with check (exists (select 1 from public.meetings m where m.meeting_id = meeting_attendance.meeting_id
                 and ((public.is_committee_staff(m.committee_id) and not public.committee_frozen(m.committee_id)) or (select public.is_super_user()))));

-- rooms
drop policy if exists rooms_staff_write on public.rooms;
create policy rooms_staff_write on public.rooms for all to authenticated
  using ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()))
  with check ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));

-- tariff_history: SELECT abierto al admin; INSERT (cambio de cuota) se congela.
drop policy if exists tariff_admin on public.tariff_history;
create policy tariff_admin on public.tariff_history for all to authenticated
  using (public.is_committee_admin(committee_id) or (select public.is_super_user()))
  with check ((public.is_committee_admin(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));

-- anomaly_reports: reportar desperfecto es una función del inmueble -> se congela.
drop policy if exists anomalies_member_insert on public.anomaly_reports;
create policy anomalies_member_insert on public.anomaly_reports for insert to authenticated
  with check (public.is_committee_member(committee_id) and not public.committee_frozen(committee_id));
drop policy if exists anomalies_staff_update on public.anomaly_reports;
create policy anomalies_staff_update on public.anomaly_reports for update to authenticated
  using (
    (public.is_committee_admin(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user())
    or exists (select 1 from public.committee_roles cr
               where cr.committee_id = anomaly_reports.committee_id and cr.user_id = (select auth.uid())
                 and cr.role = any (array['admin'::committee_role_type,'vocal'::committee_role_type])
                 and not public.committee_frozen(anomaly_reports.committee_id)));

-- contracts (tabla)
drop policy if exists contracts_staff_insert on public.contracts;
create policy contracts_staff_insert on public.contracts for insert to authenticated
  with check ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));
drop policy if exists contracts_staff_update on public.contracts;
create policy contracts_staff_update on public.contracts for update to authenticated
  using ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()))
  with check ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));
drop policy if exists contracts_staff_delete on public.contracts;
create policy contracts_staff_delete on public.contracts for delete to authenticated
  using ((public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id)) or (select public.is_super_user()));

-- contracts (bucket en storage.objects)
drop policy if exists contracts_staff_upload on storage.objects;
create policy contracts_staff_upload on storage.objects for insert to authenticated
  with check (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(name))[1]
        and ((public.is_committee_staff(cm.committee_id) and not public.committee_frozen(cm.committee_id)) or (select public.is_super_user()))));
drop policy if exists contracts_staff_update_obj on storage.objects;
create policy contracts_staff_update_obj on storage.objects for update to authenticated
  using (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(name))[1]
        and ((public.is_committee_staff(cm.committee_id) and not public.committee_frozen(cm.committee_id)) or (select public.is_super_user()))));
drop policy if exists contracts_staff_delete_obj on storage.objects;
create policy contracts_staff_delete_obj on storage.objects for delete to authenticated
  using (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(name))[1]
        and ((public.is_committee_staff(cm.committee_id) and not public.committee_frozen(cm.committee_id)) or (select public.is_super_user()))));

-- ---------------------------------------------------------------------------
-- 4) Aviso al admin al suspender / reactivar (campana + push vía trg_notify_push).
create or replace function public.notify_account_suspension()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.suspended_at is not null and old.suspended_at is null then
    insert into public.notifications (user_id, type, title, description)
    values (new.user_id, 'account_suspended', 'Cuenta suspendida',
      'Tu cuenta fue suspendida. Tus inmuebles quedaron en solo lectura; nadie puede registrar movimientos. Contacta a soporte para reactivarla.');
  elsif new.suspended_at is null and old.suspended_at is not null then
    insert into public.notifications (user_id, type, title, description)
    values (new.user_id, 'account_reactivated', 'Cuenta reactivada',
      'Tu cuenta fue reactivada. Ya puedes operar tus inmuebles con normalidad.');
  end if;
  return new;
end; $$;
revoke all on function public.notify_account_suspension() from public, anon, authenticated;

drop trigger if exists trg_notify_account_suspension on public.users;
create trigger trg_notify_account_suspension
  after update of suspended_at on public.users
  for each row execute function public.notify_account_suspension();
