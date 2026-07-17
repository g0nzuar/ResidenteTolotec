-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629042135.
-- Nuevos tipos de notificación para cubrir todos los eventos.
alter type notification_type add value if not exists 'payment_cancelled';
alter type notification_type add value if not exists 'anomaly_attended';
alter type notification_type add value if not exists 'announcement_read';
