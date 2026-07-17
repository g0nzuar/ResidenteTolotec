-- Tipo de inmueble (renta vs. residencial) + transparencia financiera opcional.
--
-- `property_kind` solo cambia el VOCABULARIO que muestra la app (CommitteeVocab
-- en el cliente); no afecta lógica de negocio ni RLS por sí solo.
--
-- `share_finances` (apagado por default, solo tiene sentido en residenciales):
-- si el administrador lo activa, los residentes pueden ver el resumen de
-- recaudado/gastado de SU inmueble. Los gastos (categoría, monto, fecha,
-- descripción) no son datos personales de otro residente, así que se exponen
-- como filas normales de `expenses`. Los PAGOS individuales de otros residentes
-- SÍ son datos personales y nunca se exponen fila por fila: el residente solo
-- ve el agregado (suma) vía la función `committee_finance_summary`.

alter table public.committees
  add column if not exists property_kind text not null default 'rental'
    check (property_kind in ('rental', 'residential')),
  add column if not exists share_finances boolean not null default false;

-- ---------------------------------------------------------------------------
-- expenses: SELECT adicional para residentes cuando el admin activó la
-- transparencia. La política de staff (`expenses_admin`, FOR ALL) no cambia.
drop policy if exists expenses_member_select_if_shared on public.expenses;
create policy expenses_member_select_if_shared on public.expenses for select to authenticated
  using (
    public.is_committee_member(committee_id)
    and exists (
      select 1 from public.committees c
      where c.committee_id = expenses.committee_id and c.share_finances = true
    )
  );

-- ---------------------------------------------------------------------------
-- Resumen agregado de pagos para el residente (nunca filas individuales de
-- otros). Valida membresía + `share_finances` dentro de la función.
create or replace function public.committee_finance_summary(cid uuid)
returns table (recaudado numeric, desde timestamptz, hasta timestamptz)
language sql stable security definer set search_path = public as $$
  select
    coalesce(sum(p.amount), 0) as recaudado,
    min(p.payment_date) as desde,
    max(p.payment_date) as hasta
  from public.payments p
  where p.committee_id = cid
    and p.is_cancelled = false
    and public.is_committee_member(cid)
    and exists (select 1 from public.committees c where c.committee_id = cid and c.share_finances = true);
$$;
revoke execute on function public.committee_finance_summary(uuid) from public, anon;
grant execute on function public.committee_finance_summary(uuid) to authenticated;
