-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629203618.
-- Reuniones convocadas por el staff (vocal/tesorero) + registro de asistencia.
create table if not exists public.meetings (
  meeting_id    uuid primary key default gen_random_uuid(),
  committee_id  uuid not null references public.committees(committee_id) on delete cascade,
  created_by_id uuid references public.users(user_id),
  reason        text not null,
  place         text not null,
  scheduled_at  timestamptz not null,
  status        text not null default 'active' check (status in ('active','finished')),
  created_at    timestamptz not null default now(),
  finished_at   timestamptz
);
alter table public.meetings enable row level security;

drop policy if exists meetings_staff_write on public.meetings;
create policy meetings_staff_write on public.meetings for all
  using ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user())
  with check ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user());

drop policy if exists meetings_member_read on public.meetings;
create policy meetings_member_read on public.meetings for select
  using (public.is_committee_member(committee_id) or public.is_super_user());

-- Asistencia (quién asistió). La gestiona el staff; se usa para el reporte.
create table if not exists public.meeting_attendance (
  meeting_id uuid not null references public.meetings(meeting_id) on delete cascade,
  member_id  uuid not null references public.committee_members(member_id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (meeting_id, member_id)
);
alter table public.meeting_attendance enable row level security;

drop policy if exists attendance_staff on public.meeting_attendance;
create policy attendance_staff on public.meeting_attendance for all
  using (exists (
    select 1 from public.meetings m
    where m.meeting_id = meeting_attendance.meeting_id
      and ((public.is_committee_staff(m.committee_id) and public.ine_approved()) or public.is_super_user())
  ))
  with check (exists (
    select 1 from public.meetings m
    where m.meeting_id = meeting_attendance.meeting_id
      and ((public.is_committee_staff(m.committee_id) and public.ine_approved()) or public.is_super_user())
  ));

-- Al convocar: notifica a todos los vecinos del comité con cuenta.
create or replace function public.notify_meeting_called() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.notifications (user_id, committee_id, type, title, description, data)
  select cm.user_id, new.committee_id, 'meeting_called', 'Reunión convocada',
         new.reason || ' · ' || new.place,
         jsonb_build_object('meeting_id', new.meeting_id)
  from public.committee_members cm
  where cm.committee_id = new.committee_id and cm.user_id is not null and cm.user_id <> new.created_by_id;
  return new;
end; $$;
drop trigger if exists trg_notify_meeting_called on public.meetings;
create trigger trg_notify_meeting_called after insert on public.meetings
  for each row execute function public.notify_meeting_called();
