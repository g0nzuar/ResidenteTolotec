-- Inquilino Tolotec — tipos de notificación para suspensión de cuenta.
-- El super usuario puede inhabilitar (suspender) a un administrador; se le avisa
-- al suspender y al reactivar. Valores nuevos en su propia migración para que
-- queden commiteados antes de usarse (mismo patrón que 054 -> 055).
alter type public.notification_type add value if not exists 'account_suspended';
alter type public.notification_type add value if not exists 'account_reactivated';
