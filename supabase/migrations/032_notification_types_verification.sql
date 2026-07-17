-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629170652.
-- Nuevos tipos de notificación para la verificación (INE + comité).
alter type public.notification_type add value if not exists 'ine_submitted';
alter type public.notification_type add value if not exists 'ine_approved';
alter type public.notification_type add value if not exists 'ine_rejected';
alter type public.notification_type add value if not exists 'committee_pending';
alter type public.notification_type add value if not exists 'committee_verified';
