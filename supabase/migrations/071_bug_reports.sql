-- Reporte de error de la app: cualquier usuario (admin, auxiliar, residente)
-- manda un reporte al Superadmin (texto + captura opcional). Sin acuse de
-- vuelta al usuario que reportó (decisión de producto). Mismo espíritu que
-- anomaly_reports, pero SIN atarse a un comité (committee_id opcional) y
-- notificando a TODOS los superusuarios en vez de al staff de un comité.

create table public.bug_reports (
  bug_report_id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.users(user_id) on delete cascade,
  committee_id uuid references public.committees(committee_id) on delete set null,
  description text not null,
  screenshot_path text,
  status text not null default 'pending' check (status in ('pending', 'attended')),
  attended_by_id uuid references public.users(user_id) on delete set null,
  attended_at timestamptz,
  created_at timestamptz not null default now()
);

create index idx_bug_reports_reporter on public.bug_reports(reporter_id);

alter table public.bug_reports enable row level security;

create policy bug_reports_insert on public.bug_reports for insert to authenticated
  with check (reporter_id = (select auth.uid()));
create policy bug_reports_select on public.bug_reports for select to authenticated
  using (reporter_id = (select auth.uid()) or (select public.is_super_user()));
create policy bug_reports_super_update on public.bug_reports for update to authenticated
  using ((select public.is_super_user()))
  with check ((select public.is_super_user()));

grant select, insert on public.bug_reports to authenticated;
grant update on public.bug_reports to authenticated;

-- Storage: bucket privado, carpeta = auth.uid() del reportante (mismo patrón
-- que el bucket 'ine').
insert into storage.buckets (id, name, public)
values ('bug_reports', 'bug_reports', false)
on conflict (id) do nothing;

create policy bug_reports_owner_upload on storage.objects for insert to authenticated
  with check (
    bucket_id = 'bug_reports'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
create policy bug_reports_read on storage.objects for select to authenticated
  using (
    bucket_id = 'bug_reports'
    and ((storage.foldername(name))[1] = (select auth.uid())::text or (select public.is_super_user()))
  );

-- Nuevo valor del enum notification_type. NO se usa en esta misma migración
-- (Postgres no permite usar un valor de enum recién agregado dentro de la
-- misma transacción) — el trigger que lo usa va en la migración 072, mismo
-- patrón que 054/055 (payment_due_soon/today) en este repo.
alter type public.notification_type add value if not exists 'bug_reported';
