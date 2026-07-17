-- Archivar inmueble (baja lógica). El administrador puede eliminar un inmueble:
-- si tiene habitantes o pagos, se ARCHIVA (archived_at) para no romper el audit
-- trail inmutable; si está vacío, la app hace DELETE real. La lista "Mis
-- inmuebles" oculta los archivados (archived_at is not null).
alter table public.committees
  add column if not exists archived_at timestamptz;
