-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260702042107
-- (nombre original: p5_setbased_rls_helpers_for_scale).
-- P5: helpers SECURITY DEFINER SIN argumento de fila que devuelven el conjunto de
-- comités/miembros del usuario actual. Al usarse como `col in (select f())` el planner
-- los evalúa UNA vez (InitPlan) en vez de por fila -> elimina el costo O(n) de
-- is_committee_staff(committee_id) en tablas grandes. Siguen siendo SECURITY DEFINER
-- (bypassean RLS de committees/committee_roles) => misma seguridad, sin recursión.

create or replace function public.my_staff_committees()
returns setof uuid language sql stable security definer set search_path to 'public' as $$
  select committee_id from public.committees      where admin_id = auth.uid()
  union
  select committee_id from public.committee_roles where user_id = auth.uid() and role in ('admin','vocal');
$$;

create or replace function public.my_member_ids()
returns setof uuid language sql stable security definer set search_path to 'public' as $$
  select member_id from public.committee_members where user_id = auth.uid();
$$;

revoke execute on function public.my_staff_committees() from public, anon;
revoke execute on function public.my_member_ids()       from public, anon;
grant  execute on function public.my_staff_committees() to authenticated;
grant  execute on function public.my_member_ids()       to authenticated;

-- ---- payments SELECT (hot) ----
drop policy if exists payments_select on public.payments;
create policy payments_select on public.payments for select to authenticated
  using (
    (select public.is_super_user())
    or committee_id in (select public.my_staff_committees())
    or member_id   in (select public.my_member_ids())
  );

-- ---- receipts SELECT (hot) ----
drop policy if exists receipts_select on public.receipts;
create policy receipts_select on public.receipts for select to authenticated
  using (
    (select public.is_super_user())
    or committee_id in (select public.my_staff_committees())
    or member_id   in (select public.my_member_ids())
  );

-- ---- committee_members SELECT (hot: padrón/morosos) ----
drop policy if exists members_select on public.committee_members;
create policy members_select on public.committee_members for select to authenticated
  using (
    (select public.is_super_user())
    or committee_id in (select public.my_staff_committees())
    or user_id = (select auth.uid())
  );
