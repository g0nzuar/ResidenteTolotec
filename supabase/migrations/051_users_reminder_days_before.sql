-- Inquilino Tolotec — Fase 1(b), delta de dominio.
-- "Recordar X días antes" del vencimiento es GLOBAL por administrador (un valor,
-- default 3). Solo relevante para admins, pero la columna es inofensiva en el resto.
-- La periodicidad Diaria ignora este valor (avisa el mismo día; ver migr. 055).
alter table public.users
  add column if not exists reminder_days_before smallint not null default 3;

comment on column public.users.reminder_days_before is
  'Días de anticipación para recordatorios de vencimiento (global del administrador, default 3).';
