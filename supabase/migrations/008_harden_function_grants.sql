-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260627040954.
-- Las funciones helper no deben ser invocables como RPC por anónimos.
-- El trigger handle_new_user no necesita EXECUTE para nadie (lo corre el sistema).
revoke execute on function public.handle_new_user() from public;

-- Los helpers de RLS solo los necesita el rol authenticated (al evaluar políticas);
-- se les quita a public/anon y se concede solo a authenticated.
revoke execute on function public.is_super_user() from public;
revoke execute on function public.is_committee_admin(uuid) from public;
revoke execute on function public.is_committee_member(uuid) from public;
grant execute on function public.is_super_user() to authenticated;
grant execute on function public.is_committee_admin(uuid) to authenticated;
grant execute on function public.is_committee_member(uuid) to authenticated;
