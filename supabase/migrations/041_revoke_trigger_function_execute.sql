-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629204333.
-- Las funciones de trigger no deben ser invocables por RPC (higiene de advisors).
revoke execute on function public.notify_ine_status() from public, anon, authenticated;
revoke execute on function public.notify_committee_verification() from public, anon, authenticated;
revoke execute on function public.notify_join_requested() from public, anon, authenticated;
revoke execute on function public.handle_join_decision() from public, anon, authenticated;
revoke execute on function public.notify_meeting_called() from public, anon, authenticated;
revoke execute on function public.notify_new_announcement() from public, anon, authenticated;
