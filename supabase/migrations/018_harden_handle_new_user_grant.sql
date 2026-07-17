-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260628154057.
-- handle_new_user es función de trigger (la dispara auth.users como definer);
-- no necesita ser invocable por RPC. Revocar EXECUTE quita el warning sin romper el trigger.
revoke execute on function public.handle_new_user() from public, anon, authenticated;
