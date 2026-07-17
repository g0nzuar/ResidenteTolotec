-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260703170418
-- (nombre original: account_deletion_add_deleted_at).
-- Soporte de eliminación de cuenta (ARCO/LFPDPPP). La fila de users se conserva
-- como "tumba" anonimizada por el audit trail inmutable (pagos/recibos referencian
-- al usuario con RESTRICT); el PII se borra y el login se deshabilita.
alter table public.users add column if not exists deleted_at timestamptz;
comment on column public.users.deleted_at is
  'Marca de anonimización por eliminación de cuenta. La fila se conserva por el audit trail; el PII fue borrado.';
