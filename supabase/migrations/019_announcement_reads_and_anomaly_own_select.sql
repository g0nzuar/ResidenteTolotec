-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260628184741.
-- Acuses de lectura de avisos: cada usuario marca el suyo; el staff ve todos
-- los de su comité. Reemplaza el rastreo frágil basado en notificaciones.
create table if not exists public.announcement_reads (
  announcement_id uuid not null references public.announcements(announcement_id) on delete cascade,
  user_id uuid not null references public.users(user_id) on delete cascade,
  committee_id uuid not null references public.committees(committee_id) on delete cascade,
  read_at timestamptz not null default now(),
  primary key (announcement_id, user_id)
);

create index if not exists idx_announcement_reads_committee on public.announcement_reads(committee_id);

alter table public.announcement_reads enable row level security;

-- Cada quien inserta/ve/borra su propio acuse.
create policy announcement_reads_own on public.announcement_reads
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- El tesorero/vocal (staff) ve todos los acuses de su comité.
create policy announcement_reads_staff_select on public.announcement_reads
  for select to authenticated
  using (is_committee_staff(committee_id) or is_super_user());

grant select, insert, update, delete on public.announcement_reads to authenticated;

-- El vecino puede ver SUS propios reportes de anomalía (antes solo el staff).
create policy anomalies_own_select on public.anomaly_reports
  for select to authenticated
  using (created_by_id = auth.uid());
