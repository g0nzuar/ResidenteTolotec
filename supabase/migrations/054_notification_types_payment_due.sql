-- Inquilino Tolotec — Fase 1(b), delta de dominio.
-- Tipos nuevos para los recordatorios de vencimiento de renta. El trigger de push
-- existente (`trg_notify_push` sobre `notifications`) los cubre automáticamente.
-- En migración aparte porque un valor de enum recién agregado no puede usarse en la
-- misma transacción; el job que los inserta vive en la migr. 055.
alter type public.notification_type add value if not exists 'payment_due_soon';
alter type public.notification_type add value if not exists 'payment_due_today';
