-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260628153849.
-- Helper: ¿el usuario es STAFF del comité (tesorero o vocal)? Distinto de
-- is_committee_member, que también incluye a los vecinos.
create or replace function public.is_committee_staff(cid uuid)
returns boolean
language sql
stable security definer
set search_path to 'public'
as $$
  select public.is_committee_admin(cid)
    or exists (
      select 1 from public.committee_roles
      where committee_id = cid and user_id = auth.uid() and role in ('admin','vocal')
    );
$$;

-- PAGOS: staff/super ven todo; el vecino solo SUS pagos (los de su ficha).
drop policy if exists "payments_select" on public.payments;
create policy "payments_select" on public.payments
  for select using (
    is_committee_staff(committee_id) or is_super_user()
    or member_id in (
      select member_id from public.committee_members
      where committee_id = payments.committee_id and user_id = auth.uid()
    )
  );

-- Solo el staff registra/anula pagos (el vecino NO).
drop policy if exists "payments_write" on public.payments;
create policy "payments_write" on public.payments
  for all using (is_committee_staff(committee_id) or is_super_user())
  with check (is_committee_staff(committee_id) or is_super_user());

-- RECIBOS: staff/super ven todo; el vecino solo los suyos.
drop policy if exists "receipts_select" on public.receipts;
create policy "receipts_select" on public.receipts
  for select using (
    is_committee_staff(committee_id) or is_super_user()
    or member_id in (
      select member_id from public.committee_members
      where committee_id = receipts.committee_id and user_id = auth.uid()
    )
  );

-- PADRÓN: staff/super ven todos los vecinos; el vecino solo su propia ficha.
drop policy if exists "members_select" on public.committee_members;
create policy "members_select" on public.committee_members
  for select using (
    is_committee_staff(committee_id) or is_super_user() or user_id = auth.uid()
  );

-- AVISOS: solo el staff publica (el vecino solo lee, vía announcements_select).
drop policy if exists "announcements_write" on public.announcements;
create policy "announcements_write" on public.announcements
  for all using (is_committee_staff(committee_id) or is_super_user())
  with check (is_committee_staff(committee_id) or is_super_user());
