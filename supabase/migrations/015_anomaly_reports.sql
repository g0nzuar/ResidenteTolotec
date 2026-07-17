-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260628144349.
-- Reportes de anomalías que hace el vecino (fuga, sin agua, etc.). Llegan como
-- notificación al tesorero/vocal; ellos contactan al vecino por WhatsApp.
create table if not exists public.anomaly_reports (
  anomaly_id uuid primary key default gen_random_uuid(),
  committee_id uuid not null references public.committees(committee_id),
  member_id uuid references public.committee_members(member_id),
  reporter_name varchar not null,
  reporter_phone varchar,            -- celular con WhatsApp para contactarlo
  failure_type varchar not null,
  address varchar not null,
  details text,
  status varchar not null default 'pending',  -- 'pending' | 'attended'
  attended_by_id uuid references public.users(user_id),
  attended_at timestamptz,
  created_by_id uuid references public.users(user_id),
  created_at timestamptz not null default now()
);

alter table public.anomaly_reports enable row level security;

-- Un miembro del comité (vecino) puede crear un reporte de su comité.
drop policy if exists "anomalies_member_insert" on public.anomaly_reports;
create policy "anomalies_member_insert" on public.anomaly_reports
  for insert to authenticated
  with check (is_committee_member(committee_id));

-- Staff (tesorero/vocal) y super: ven y atienden los reportes de su comité.
drop policy if exists "anomalies_staff_select" on public.anomaly_reports;
create policy "anomalies_staff_select" on public.anomaly_reports
  for select using (
    is_committee_admin(committee_id) or is_super_user()
    or exists (select 1 from public.committee_roles cr
               where cr.committee_id = anomaly_reports.committee_id
                 and cr.user_id = auth.uid() and cr.role in ('admin','vocal'))
  );

drop policy if exists "anomalies_staff_update" on public.anomaly_reports;
create policy "anomalies_staff_update" on public.anomaly_reports
  for update using (
    is_committee_admin(committee_id) or is_super_user()
    or exists (select 1 from public.committee_roles cr
               where cr.committee_id = anomaly_reports.committee_id
                 and cr.user_id = auth.uid() and cr.role in ('admin','vocal'))
  );

-- Al reportar, notificar al tesorero y a los vocales del comité.
create or replace function public.notify_anomaly_reported()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $$
begin
  insert into public.notifications (user_id, committee_id, type, title, description, data)
  select r.u, new.committee_id, 'anomaly_reported', 'Nueva anomalía reportada',
         new.failure_type || ' — ' || new.address,
         jsonb_build_object('anomaly_id', new.anomaly_id)
  from (
    select admin_id as u from public.committees where committee_id = new.committee_id
    union
    select user_id from public.committee_roles where committee_id = new.committee_id and role in ('admin','vocal')
  ) r
  where r.u is not null;
  return new;
end;
$$;

drop trigger if exists trg_anomaly_reported on public.anomaly_reports;
create trigger trg_anomaly_reported
  after insert on public.anomaly_reports
  for each row execute function public.notify_anomaly_reported();

revoke execute on function public.notify_anomaly_reported() from public, anon, authenticated;
