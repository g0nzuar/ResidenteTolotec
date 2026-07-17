-- Inquilino Tolotec — corrección de RLS.
--
-- PROBLEMA: heredado de El Agua (migr. 028), todas las escrituras del staff exigían
-- INE aprobada por el super ANTES de operar. En El Agua tenía sentido (dinero de un
-- comité compartido). En Inquilino Tolotec el Administrador es el CLIENTE que paga y
-- administra SUS PROPIOS inmuebles: exigir aprobación del super antes de crear su
-- primer inmueble/habitante/pago rompe el onboarding y lanza
--   "new row violates row-level security policy for table ..."
-- para cualquier administrador recién registrado (INE aún 'none').
--
-- SOLUCIÓN: quitar el candado `ine_approved()` de TODAS las escrituras de operación.
-- La frontera de seguridad real se conserva intacta: identidad (admin_id = auth.uid(),
-- is_committee_staff/admin del inmueble, carpeta = member_id) + salto del super. La
-- verificación de INE deja de ser un cerrojo y pasa a ser sello/insignia (feature del
-- super usuario). NO se tocan las políticas `ine_owner_*` del bucket 'ine' (usan
-- `not ine_approved()` como cerrojo de subida hasta la aprobación: siguen igual).
-- Estilo P1: auth.uid()/is_super_user() envueltos en (select ...) (InitPlan).

-- ============ committees ============
drop policy if exists committees_admin_insert on public.committees;
create policy committees_admin_insert on public.committees for insert to authenticated
  with check ((admin_id = (select auth.uid())) or (select public.is_super_user()));
drop policy if exists committees_admin_update on public.committees;
create policy committees_admin_update on public.committees for update to authenticated
  using ((admin_id = (select auth.uid())) or (select public.is_super_user()))
  with check ((admin_id = (select auth.uid())) or (select public.is_super_user()));

-- ============ committee_members ============
drop policy if exists members_staff_insert on public.committee_members;
create policy members_staff_insert on public.committee_members for insert to authenticated
  with check (public.is_committee_staff(committee_id) or (select public.is_super_user()));
drop policy if exists members_staff_update on public.committee_members;
create policy members_staff_update on public.committee_members for update to authenticated
  using (public.is_committee_staff(committee_id) or (select public.is_super_user()))
  with check (public.is_committee_staff(committee_id) or (select public.is_super_user()));
drop policy if exists members_staff_delete on public.committee_members;
create policy members_staff_delete on public.committee_members for delete to authenticated
  using (public.is_committee_staff(committee_id) or (select public.is_super_user()));

-- ============ payments ============
drop policy if exists payments_insert on public.payments;
create policy payments_insert on public.payments for insert to authenticated
  with check (public.is_committee_staff(committee_id) or (select public.is_super_user()));
drop policy if exists payments_update on public.payments;
create policy payments_update on public.payments for update to authenticated
  using (public.is_committee_staff(committee_id) or (select public.is_super_user()))
  with check (public.is_committee_staff(committee_id) or (select public.is_super_user()));
drop policy if exists payments_delete on public.payments;
create policy payments_delete on public.payments for delete to authenticated
  using (public.is_committee_staff(committee_id) or (select public.is_super_user()));

-- ============ receipts (UPDATE conserva la rama del acuse del habitante) ============
drop policy if exists receipts_insert on public.receipts;
create policy receipts_insert on public.receipts for insert to authenticated
  with check (public.is_committee_admin(committee_id) or (select public.is_super_user()));
drop policy if exists receipts_update on public.receipts;
create policy receipts_update on public.receipts for update to authenticated
  using (
    public.is_committee_admin(committee_id) or (select public.is_super_user())
    or exists (select 1 from public.committee_members m where m.member_id = receipts.member_id and m.user_id = (select auth.uid())))
  with check (
    public.is_committee_admin(committee_id) or (select public.is_super_user())
    or exists (select 1 from public.committee_members m where m.member_id = receipts.member_id and m.user_id = (select auth.uid())));
drop policy if exists receipts_delete on public.receipts;
create policy receipts_delete on public.receipts for delete to authenticated
  using (public.is_committee_admin(committee_id) or (select public.is_super_user()));

-- ============ expenses ============
drop policy if exists expenses_admin on public.expenses;
create policy expenses_admin on public.expenses for all to authenticated
  using (public.is_committee_admin(committee_id) or (select public.is_super_user()))
  with check (public.is_committee_admin(committee_id) or (select public.is_super_user()));

-- ============ announcements ============
drop policy if exists announcements_insert on public.announcements;
create policy announcements_insert on public.announcements for insert to authenticated
  with check (public.is_committee_staff(committee_id) or (select public.is_super_user()));
drop policy if exists announcements_update on public.announcements;
create policy announcements_update on public.announcements for update to authenticated
  using (public.is_committee_staff(committee_id) or (select public.is_super_user()))
  with check (public.is_committee_staff(committee_id) or (select public.is_super_user()));
drop policy if exists announcements_delete on public.announcements;
create policy announcements_delete on public.announcements for delete to authenticated
  using (public.is_committee_staff(committee_id) or (select public.is_super_user()));

-- ============ meetings ============
drop policy if exists meetings_staff_insert on public.meetings;
create policy meetings_staff_insert on public.meetings for insert to authenticated
  with check (public.is_committee_staff(committee_id) or (select public.is_super_user()));
drop policy if exists meetings_staff_update on public.meetings;
create policy meetings_staff_update on public.meetings for update to authenticated
  using (public.is_committee_staff(committee_id) or (select public.is_super_user()))
  with check (public.is_committee_staff(committee_id) or (select public.is_super_user()));
drop policy if exists meetings_staff_delete on public.meetings;
create policy meetings_staff_delete on public.meetings for delete to authenticated
  using (public.is_committee_staff(committee_id) or (select public.is_super_user()));

-- ============ meeting_attendance ============
drop policy if exists attendance_staff on public.meeting_attendance;
create policy attendance_staff on public.meeting_attendance for all to authenticated
  using (exists (select 1 from public.meetings m where m.meeting_id = meeting_attendance.meeting_id
                 and (public.is_committee_staff(m.committee_id) or (select public.is_super_user()))))
  with check (exists (select 1 from public.meetings m where m.meeting_id = meeting_attendance.meeting_id
                 and (public.is_committee_staff(m.committee_id) or (select public.is_super_user()))));

-- ============ rooms ============
drop policy if exists rooms_staff_write on public.rooms;
create policy rooms_staff_write on public.rooms for all to authenticated
  using (public.is_committee_staff(committee_id) or (select public.is_super_user()))
  with check (public.is_committee_staff(committee_id) or (select public.is_super_user()));

-- ============ contracts (tabla) ============
drop policy if exists contracts_staff_insert on public.contracts;
create policy contracts_staff_insert on public.contracts for insert to authenticated
  with check (public.is_committee_staff(committee_id) or (select public.is_super_user()));
drop policy if exists contracts_staff_update on public.contracts;
create policy contracts_staff_update on public.contracts for update to authenticated
  using (public.is_committee_staff(committee_id) or (select public.is_super_user()))
  with check (public.is_committee_staff(committee_id) or (select public.is_super_user()));
drop policy if exists contracts_staff_delete on public.contracts;
create policy contracts_staff_delete on public.contracts for delete to authenticated
  using (public.is_committee_staff(committee_id) or (select public.is_super_user()));

-- ============ contracts (bucket privado en storage.objects) ============
drop policy if exists contracts_staff_upload on storage.objects;
create policy contracts_staff_upload on storage.objects for insert to authenticated
  with check (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(name))[1]
        and (public.is_committee_staff(cm.committee_id) or (select public.is_super_user()))));
drop policy if exists contracts_staff_update_obj on storage.objects;
create policy contracts_staff_update_obj on storage.objects for update to authenticated
  using (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(name))[1]
        and (public.is_committee_staff(cm.committee_id) or (select public.is_super_user()))));
drop policy if exists contracts_staff_delete_obj on storage.objects;
create policy contracts_staff_delete_obj on storage.objects for delete to authenticated
  using (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(name))[1]
        and (public.is_committee_staff(cm.committee_id) or (select public.is_super_user()))));
