-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260627040847.
-- NOTA: estas políticas iniciales fueron reescritas después por
-- p1_p2_rls_perf_optimize_policies y p5_setbased_rls_helpers_for_scale.
-- ===== users =====
create policy users_select_self on public.users
  for select using (user_id = auth.uid() or public.is_super_user());
create policy users_update_self on public.users
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy users_super_all on public.users
  for all using (public.is_super_user()) with check (public.is_super_user());

-- ===== committees =====
create policy committees_select on public.committees
  for select using (public.is_committee_member(committee_id) or public.is_super_user());
create policy committees_admin_write on public.committees
  for all using (admin_id = auth.uid() or public.is_super_user())
  with check (admin_id = auth.uid() or public.is_super_user());

-- ===== committee_members =====
create policy members_select on public.committee_members
  for select using (
    public.is_committee_member(committee_id) or user_id = auth.uid() or public.is_super_user()
  );
create policy members_admin_write on public.committee_members
  for all using (public.is_committee_admin(committee_id) or public.is_super_user())
  with check (public.is_committee_admin(committee_id) or public.is_super_user());

-- ===== committee_roles =====
create policy roles_select on public.committee_roles
  for select using (
    public.is_committee_admin(committee_id) or user_id = auth.uid() or public.is_super_user()
  );
create policy roles_admin_write on public.committee_roles
  for all using (public.is_committee_admin(committee_id) or public.is_super_user())
  with check (public.is_committee_admin(committee_id) or public.is_super_user());

-- ===== payments =====
create policy payments_select on public.payments
  for select using (public.is_committee_member(committee_id) or public.is_super_user());
create policy payments_write on public.payments
  for all using (public.is_committee_member(committee_id) or public.is_super_user())
  with check (public.is_committee_member(committee_id) or public.is_super_user());

-- ===== expenses (solo admin/super) =====
create policy expenses_admin on public.expenses
  for all using (public.is_committee_admin(committee_id) or public.is_super_user())
  with check (public.is_committee_admin(committee_id) or public.is_super_user());

-- ===== receipts =====
create policy receipts_select on public.receipts
  for select using (public.is_committee_member(committee_id) or public.is_super_user());
create policy receipts_admin_write on public.receipts
  for all using (public.is_committee_admin(committee_id) or public.is_super_user())
  with check (public.is_committee_admin(committee_id) or public.is_super_user());
-- el vecino dueño puede dar acuse (update) de su propio recibo
create policy receipts_member_ack on public.receipts
  for update using (
    exists(select 1 from public.committee_members m
           where m.member_id = receipts.member_id and m.user_id = auth.uid())
  );

-- ===== announcements =====
create policy announcements_select on public.announcements
  for select using (public.is_committee_member(committee_id) or public.is_super_user());
create policy announcements_write on public.announcements
  for all using (public.is_committee_member(committee_id) or public.is_super_user())
  with check (public.is_committee_member(committee_id) or public.is_super_user());

-- ===== notifications (cada quien las suyas) =====
create policy notifications_own on public.notifications
  for all using (user_id = auth.uid() or public.is_super_user())
  with check (user_id = auth.uid() or public.is_super_user());

-- ===== tariff_history (admin/super) =====
create policy tariff_admin on public.tariff_history
  for all using (public.is_committee_admin(committee_id) or public.is_super_user())
  with check (public.is_committee_admin(committee_id) or public.is_super_user());
