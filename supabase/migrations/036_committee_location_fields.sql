-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629202322.
-- Ubicación estructurada del comité (para descubrir/filtrar por localidad).
alter table public.committees
  add column if not exists state        text,
  add column if not exists municipality text,
  add column if not exists locality     text;
