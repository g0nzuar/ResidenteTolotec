-- El Auxiliar (vocal) registra pagos y el flujo genera el recibo en el acto:
-- receipts_insert/update exigían is_committee_admin, por lo que al vocal se le
-- guardaba el pago pero el INSERT del recibo devolvía 403 y el flujo tronaba.
-- Se abren a is_committee_staff (admin + vocal) con el mismo candado de
-- congelado. receipts_delete queda admin-only (audit trail; la app no borra).
-- La rama del residente en UPDATE (acuse de su propio recibo) no cambia.

drop policy if exists receipts_insert on public.receipts;
create policy receipts_insert on public.receipts for insert to authenticated
  with check (
    (public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id))
    or (select public.is_super_user())
  );

drop policy if exists receipts_update on public.receipts;
create policy receipts_update on public.receipts for update to authenticated
  using (
    (public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id))
    or (select public.is_super_user())
    or exists (
      select 1 from public.committee_members m
      where m.member_id = receipts.member_id and m.user_id = (select auth.uid())
    )
  )
  with check (
    (public.is_committee_staff(committee_id) and not public.committee_frozen(committee_id))
    or (select public.is_super_user())
    or exists (
      select 1 from public.committee_members m
      where m.member_id = receipts.member_id and m.user_id = (select auth.uid())
    )
  );
