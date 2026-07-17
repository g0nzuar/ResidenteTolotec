-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260702023505
-- (nombre original: p4_revoke_anon_execute_on_rls_helpers).
-- P4 (parte segura): quitar EXECUTE a anon/PUBLIC de los helpers SECURITY DEFINER
-- usados SOLO dentro de políticas RLS. `authenticated` conserva su grant explícito
-- (lo necesita para evaluar las políticas), por lo que la app no se ve afectada.
-- No se tocan committee_staff/discover_committees/leave_committee/ine_approved
-- (son RPCs que la app llama autenticada, o helper que authenticated requiere).

revoke execute on function public.is_committee_admin(uuid)  from anon;
revoke execute on function public.is_committee_member(uuid)  from anon;
revoke execute on function public.is_super_user()            from anon;
revoke execute on function public.is_committee_staff(uuid)   from public, anon;
