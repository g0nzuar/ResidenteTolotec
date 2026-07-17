-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260628200921.
-- El tesorero (admin) Y el vocal pueden crear/editar/archivar vecinos del padrón
-- (antes solo el admin). Reemplaza members_admin_write por una política de staff.
drop policy if exists members_admin_write on public.committee_members;

create policy members_staff_write on public.committee_members
  for all to authenticated
  using (is_committee_staff(committee_id) or is_super_user())
  with check (is_committee_staff(committee_id) or is_super_user());
