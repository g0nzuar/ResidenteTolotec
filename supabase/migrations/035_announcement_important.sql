-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629201902.
-- Aviso importante/persistente: se fija para el vecino y el push puede ser sticky.
alter table public.announcements add column if not exists is_important boolean not null default false;

create or replace function public.notify_new_announcement()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
begin
  insert into public.notifications (user_id, committee_id, type, title, description, data)
  select r.u, new.committee_id, 'new_announcement', new.title, new.content,
         jsonb_build_object('announcement_id', new.announcement_id, 'important', new.is_important)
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
$function$;
