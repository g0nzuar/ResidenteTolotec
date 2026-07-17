-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260702022939
-- (nombre original: p1_p2_rls_perf_optimize_policies).
-- ⚠️ NOTA INQUILINO TOLOTEC: committees_admin_insert conserva el "not exists"
--    del 1:1 tesorero-comité; en el proyecto nuevo hay que quitarlo (1 admin :
--    N inmuebles). Ver docs/SETUP_BACKEND.md.
-- P1: wrap auth.uid()/is_super_user()/ine_approved() in (select ...) so they are
--     evaluated once per query (InitPlan) instead of once per row.
-- P2: eliminate multiple permissive policies per role/action (merge ALL policies,
--     or split ALL into INSERT/UPDATE/DELETE when a broader SELECT policy coexists),
--     and scope every policy to the `authenticated` role instead of `public`.

-- ============ users ============
drop policy if exists users_super_all   on public.users;
drop policy if exists users_select_self on public.users;
drop policy if exists users_update_self on public.users;

create policy users_select on public.users for select to authenticated
  using ((user_id = (select auth.uid())) or (select public.is_super_user()));
create policy users_insert on public.users for insert to authenticated
  with check ((select public.is_super_user()));
create policy users_update on public.users for update to authenticated
  using ((user_id = (select auth.uid())) or (select public.is_super_user()))
  with check ((user_id = (select auth.uid())) or (select public.is_super_user()));
create policy users_delete on public.users for delete to authenticated
  using ((select public.is_super_user()));

-- ============ committees ============
drop policy if exists committees_select        on public.committees;
drop policy if exists committees_admin_insert   on public.committees;
drop policy if exists committees_admin_update   on public.committees;
drop policy if exists committees_super_delete    on public.committees;

create policy committees_select on public.committees for select to authenticated
  using (public.is_committee_member(committee_id) or (select public.is_super_user()));
create policy committees_admin_insert on public.committees for insert to authenticated
  with check (
    ((admin_id = (select auth.uid())) and (select public.ine_approved())
      and not exists (select 1 from public.committees c2 where c2.admin_id = (select auth.uid())))
    or (select public.is_super_user()));
create policy committees_admin_update on public.committees for update to authenticated
  using (((admin_id = (select auth.uid())) and (select public.ine_approved())) or (select public.is_super_user()))
  with check (((admin_id = (select auth.uid())) and (select public.ine_approved())) or (select public.is_super_user()));
create policy committees_super_delete on public.committees for delete to authenticated
  using ((select public.is_super_user()));

-- ============ committee_members ============
drop policy if exists members_select      on public.committee_members;
drop policy if exists members_staff_write on public.committee_members;

create policy members_select on public.committee_members for select to authenticated
  using (public.is_committee_staff(committee_id) or (select public.is_super_user()) or (user_id = (select auth.uid())));
create policy members_staff_insert on public.committee_members for insert to authenticated
  with check ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));
create policy members_staff_update on public.committee_members for update to authenticated
  using ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()))
  with check ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));
create policy members_staff_delete on public.committee_members for delete to authenticated
  using ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));

-- ============ payments ============
drop policy if exists payments_select on public.payments;
drop policy if exists payments_write  on public.payments;

create policy payments_select on public.payments for select to authenticated
  using (
    public.is_committee_staff(committee_id) or (select public.is_super_user())
    or (member_id in (select cm.member_id from public.committee_members cm
                      where cm.committee_id = payments.committee_id and cm.user_id = (select auth.uid()))));
create policy payments_insert on public.payments for insert to authenticated
  with check ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));
create policy payments_update on public.payments for update to authenticated
  using ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()))
  with check ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));
create policy payments_delete on public.payments for delete to authenticated
  using ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));

-- ============ receipts ============
drop policy if exists receipts_select      on public.receipts;
drop policy if exists receipts_admin_write on public.receipts;
drop policy if exists receipts_member_ack  on public.receipts;

create policy receipts_select on public.receipts for select to authenticated
  using (
    public.is_committee_staff(committee_id) or (select public.is_super_user())
    or (member_id in (select cm.member_id from public.committee_members cm
                      where cm.committee_id = receipts.committee_id and cm.user_id = (select auth.uid()))));
create policy receipts_insert on public.receipts for insert to authenticated
  with check ((public.is_committee_admin(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));
-- UPDATE covers admin writes AND the member's own acknowledgement (merged to avoid overlap)
create policy receipts_update on public.receipts for update to authenticated
  using (
    (public.is_committee_admin(committee_id) and (select public.ine_approved())) or (select public.is_super_user())
    or exists (select 1 from public.committee_members m where m.member_id = receipts.member_id and m.user_id = (select auth.uid())))
  with check (
    (public.is_committee_admin(committee_id) and (select public.ine_approved())) or (select public.is_super_user())
    or exists (select 1 from public.committee_members m where m.member_id = receipts.member_id and m.user_id = (select auth.uid())));
create policy receipts_delete on public.receipts for delete to authenticated
  using ((public.is_committee_admin(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));

-- ============ expenses ============
drop policy if exists expenses_admin on public.expenses;
create policy expenses_admin on public.expenses for all to authenticated
  using ((public.is_committee_admin(committee_id) and (select public.ine_approved())) or (select public.is_super_user()))
  with check ((public.is_committee_admin(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));

-- ============ committee_roles ============
drop policy if exists roles_select      on public.committee_roles;
drop policy if exists roles_admin_write on public.committee_roles;

create policy roles_select on public.committee_roles for select to authenticated
  using (public.is_committee_admin(committee_id) or (user_id = (select auth.uid())) or (select public.is_super_user()));
create policy roles_admin_insert on public.committee_roles for insert to authenticated
  with check (public.is_committee_admin(committee_id) or (select public.is_super_user()));
create policy roles_admin_update on public.committee_roles for update to authenticated
  using (public.is_committee_admin(committee_id) or (select public.is_super_user()))
  with check (public.is_committee_admin(committee_id) or (select public.is_super_user()));
create policy roles_admin_delete on public.committee_roles for delete to authenticated
  using (public.is_committee_admin(committee_id) or (select public.is_super_user()));

-- ============ announcements ============
drop policy if exists announcements_select on public.announcements;
drop policy if exists announcements_write  on public.announcements;

create policy announcements_select on public.announcements for select to authenticated
  using (public.is_committee_member(committee_id) or (select public.is_super_user()));
create policy announcements_insert on public.announcements for insert to authenticated
  with check ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));
create policy announcements_update on public.announcements for update to authenticated
  using ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()))
  with check ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));
create policy announcements_delete on public.announcements for delete to authenticated
  using ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));

-- ============ notifications ============
drop policy if exists notifications_own                  on public.notifications;
drop policy if exists notifications_committee_staff_read on public.notifications;

create policy notifications_select on public.notifications for select to authenticated
  using (
    (user_id = (select auth.uid())) or (select public.is_super_user())
    or ((committee_id is not null) and (public.is_committee_admin(committee_id)
        or exists (select 1 from public.committee_roles cr
                   where cr.committee_id = notifications.committee_id and cr.user_id = (select auth.uid())
                     and cr.role = any (array['admin'::committee_role_type,'vocal'::committee_role_type])))));
create policy notifications_insert on public.notifications for insert to authenticated
  with check ((user_id = (select auth.uid())) or (select public.is_super_user()));
create policy notifications_update on public.notifications for update to authenticated
  using ((user_id = (select auth.uid())) or (select public.is_super_user()))
  with check ((user_id = (select auth.uid())) or (select public.is_super_user()));
create policy notifications_delete on public.notifications for delete to authenticated
  using ((user_id = (select auth.uid())) or (select public.is_super_user()));

-- ============ tariff_history ============
drop policy if exists tariff_admin on public.tariff_history;
create policy tariff_admin on public.tariff_history for all to authenticated
  using (public.is_committee_admin(committee_id) or (select public.is_super_user()))
  with check (public.is_committee_admin(committee_id) or (select public.is_super_user()));

-- ============ anomaly_reports ============
drop policy if exists anomalies_member_insert on public.anomaly_reports;
drop policy if exists anomalies_own_select    on public.anomaly_reports;
drop policy if exists anomalies_staff_select  on public.anomaly_reports;
drop policy if exists anomalies_staff_update  on public.anomaly_reports;

create policy anomalies_select on public.anomaly_reports for select to authenticated
  using (
    (created_by_id = (select auth.uid())) or public.is_committee_admin(committee_id) or (select public.is_super_user())
    or exists (select 1 from public.committee_roles cr
               where cr.committee_id = anomaly_reports.committee_id and cr.user_id = (select auth.uid())
                 and cr.role = any (array['admin'::committee_role_type,'vocal'::committee_role_type])));
create policy anomalies_member_insert on public.anomaly_reports for insert to authenticated
  with check (public.is_committee_member(committee_id));
create policy anomalies_staff_update on public.anomaly_reports for update to authenticated
  using (
    public.is_committee_admin(committee_id) or (select public.is_super_user())
    or exists (select 1 from public.committee_roles cr
               where cr.committee_id = anomaly_reports.committee_id and cr.user_id = (select auth.uid())
                 and cr.role = any (array['admin'::committee_role_type,'vocal'::committee_role_type])));

-- ============ announcement_reads ============
drop policy if exists announcement_reads_own           on public.announcement_reads;
drop policy if exists announcement_reads_staff_select  on public.announcement_reads;

create policy announcement_reads_select on public.announcement_reads for select to authenticated
  using ((user_id = (select auth.uid())) or public.is_committee_staff(committee_id) or (select public.is_super_user()));
create policy announcement_reads_insert on public.announcement_reads for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy announcement_reads_update on public.announcement_reads for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy announcement_reads_delete on public.announcement_reads for delete to authenticated
  using (user_id = (select auth.uid()));

-- ============ committee_join_requests (both were ALL: merge into one) ============
drop policy if exists jr_own   on public.committee_join_requests;
drop policy if exists jr_staff on public.committee_join_requests;

create policy jr_access on public.committee_join_requests for all to authenticated
  using ((user_id = (select auth.uid())) or public.is_committee_staff(committee_id) or (select public.is_super_user()))
  with check ((user_id = (select auth.uid())) or public.is_committee_staff(committee_id) or (select public.is_super_user()));

-- ============ meetings ============
drop policy if exists meetings_member_read on public.meetings;
drop policy if exists meetings_staff_write on public.meetings;

create policy meetings_member_read on public.meetings for select to authenticated
  using (public.is_committee_member(committee_id) or (select public.is_super_user()));
create policy meetings_staff_insert on public.meetings for insert to authenticated
  with check ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));
create policy meetings_staff_update on public.meetings for update to authenticated
  using ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()))
  with check ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));
create policy meetings_staff_delete on public.meetings for delete to authenticated
  using ((public.is_committee_staff(committee_id) and (select public.ine_approved())) or (select public.is_super_user()));

-- ============ meeting_attendance ============
drop policy if exists attendance_staff on public.meeting_attendance;
create policy attendance_staff on public.meeting_attendance for all to authenticated
  using (exists (select 1 from public.meetings m where m.meeting_id = meeting_attendance.meeting_id
                 and ((public.is_committee_staff(m.committee_id) and (select public.ine_approved())) or (select public.is_super_user()))))
  with check (exists (select 1 from public.meetings m where m.meeting_id = meeting_attendance.meeting_id
                 and ((public.is_committee_staff(m.committee_id) and (select public.ine_approved())) or (select public.is_super_user()))));

-- ============ device_tokens ============
drop policy if exists device_tokens_own on public.device_tokens;
create policy device_tokens_own on public.device_tokens for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- ============ legal_acceptances ============
drop policy if exists legal_acc_own on public.legal_acceptances;
create policy legal_acc_own on public.legal_acceptances for all to authenticated
  using ((user_id = (select auth.uid())) or (select public.is_super_user()))
  with check ((user_id = (select auth.uid())) or (select public.is_super_user()));

-- ============ legal_documents (read stays open incl. anon for pre-login screens) ============
drop policy if exists legal_docs_read        on public.legal_documents;
drop policy if exists legal_docs_super_write on public.legal_documents;

create policy legal_docs_read on public.legal_documents for select to anon, authenticated
  using (true);
create policy legal_docs_super_insert on public.legal_documents for insert to authenticated
  with check ((select public.is_super_user()));
create policy legal_docs_super_update on public.legal_documents for update to authenticated
  using ((select public.is_super_user())) with check ((select public.is_super_user()));
create policy legal_docs_super_delete on public.legal_documents for delete to authenticated
  using ((select public.is_super_user()));
