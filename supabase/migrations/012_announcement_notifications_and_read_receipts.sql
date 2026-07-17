-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260627193824.
-- 1) Las notificaciones de aviso necesitan saber a qué comité pertenecen, para
--    que el tesorero/vocal puedan ver quién se dio por enterado.
alter table public.notifications
  add column if not exists committee_id uuid references public.committees(committee_id);

-- 2) Al publicar un aviso, notificar a TODOS los usuarios ligados al comité
--    (vecinos con cuenta, vocales y el tesorero), menos a quien lo creó.
--    Server-side: un usuario no puede insertar notificaciones de otros (RLS).
create or replace function public.notify_new_announcement()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $$
begin
  insert into public.notifications (user_id, committee_id, type, title, description, data)
  select r.u, new.committee_id, 'new_announcement', new.title, new.content,
         jsonb_build_object('announcement_id', new.announcement_id)
  from (
    select user_id as u from public.committee_members where committee_id = new.committee_id and user_id is not null
    union
    select user_id from public.committee_roles where committee_id = new.committee_id
    union
    select admin_id from public.committees where committee_id = new.committee_id
  ) r
  where r.u is not null and r.u <> new.created_by_id;
  return new;
end;
$$;

drop trigger if exists trg_new_announcement on public.announcements;
create trigger trg_new_announcement
  after insert on public.announcements
  for each row execute function public.notify_new_announcement();

revoke execute on function public.notify_new_announcement() from public, anon, authenticated;

-- 3) El tesorero y el vocal pueden LEER las notificaciones de su comité (para ver
--    quién ya se dio por enterado de cada aviso). Se suma a notifications_own.
drop policy if exists "notifications_committee_staff_read" on public.notifications;
create policy "notifications_committee_staff_read" on public.notifications
  for select using (
    committee_id is not null and (
      is_committee_admin(committee_id)
      or exists (
        select 1 from public.committee_roles cr
        where cr.committee_id = notifications.committee_id
          and cr.user_id = auth.uid()
          and cr.role in ('admin','vocal')
      )
    )
  );
