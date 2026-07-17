-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629154344.
-- El staff (tesorero/vocal) solo puede operar si su INE fue APROBADA por el super.
-- El super usuario salta toda regla (rama is_super_user()).

create or replace function public.ine_approved()
returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select ine_status = 'approved' from public.users where user_id = auth.uid()),
    false
  );
$$;
revoke execute on function public.ine_approved() from public, anon;
grant execute on function public.ine_approved() to authenticated;

-- Pagos
drop policy if exists payments_write on public.payments;
create policy payments_write on public.payments for all
  using ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user())
  with check ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user());

-- Recibos (los emite el tesorero/admin)
drop policy if exists receipts_admin_write on public.receipts;
create policy receipts_admin_write on public.receipts for all
  using ((public.is_committee_admin(committee_id) and public.ine_approved()) or public.is_super_user())
  with check ((public.is_committee_admin(committee_id) and public.ine_approved()) or public.is_super_user());

-- Avisos
drop policy if exists announcements_write on public.announcements;
create policy announcements_write on public.announcements for all
  using ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user())
  with check ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user());

-- Padrón de vecinos (alta/edición/archivo por el staff)
drop policy if exists members_staff_write on public.committee_members;
create policy members_staff_write on public.committee_members for all
  using ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user())
  with check ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user());

-- Gastos
drop policy if exists expenses_admin on public.expenses;
create policy expenses_admin on public.expenses for all
  using ((public.is_committee_admin(committee_id) and public.ine_approved()) or public.is_super_user())
  with check ((public.is_committee_admin(committee_id) and public.ine_approved()) or public.is_super_user());

-- Crear/editar comité (un tesorero nuevo necesita INE aprobada antes de crear comité)
drop policy if exists committees_admin_write on public.committees;
create policy committees_admin_write on public.committees for all
  using (((admin_id = auth.uid()) and public.ine_approved()) or public.is_super_user())
  with check (((admin_id = auth.uid()) and public.ine_approved()) or public.is_super_user());
