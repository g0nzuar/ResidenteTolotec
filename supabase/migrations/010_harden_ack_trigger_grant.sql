-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260627141052.
-- La función del trigger de acuse no debe ser invocable por RPC. Los triggers la
-- ejecutan como definer sin necesidad de EXECUTE del rol, así que revocarlo es seguro.
revoke execute on function public.notify_receipt_acknowledged() from public, anon, authenticated;
