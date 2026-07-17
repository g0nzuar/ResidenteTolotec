-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629022335.
-- pg_net: permite que un trigger de la BD llame por HTTP a la Edge Function
-- send-push cuando se inserta una notificación.
create extension if not exists pg_net;
create extension if not exists pgcrypto with schema extensions;
