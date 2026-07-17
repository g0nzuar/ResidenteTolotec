-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629202836.
-- Tipos de notificación para "seguir comité" (solicitud y decisión).
alter type public.notification_type add value if not exists 'join_requested';
alter type public.notification_type add value if not exists 'join_approved';
alter type public.notification_type add value if not exists 'join_rejected';
