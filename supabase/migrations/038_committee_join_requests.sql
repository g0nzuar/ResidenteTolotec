-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629202941.
-- NOTA INQUILINO TOLOTEC: "buscar y seguir" queda INACTIVO en la app nueva, pero
-- el esquema se conserva (la infraestructura no estorba y podría reactivarse).
-- Solicitudes de un vecino para unirse (seguir) a un comité; las aprueba el staff.
create table if not exists public.committee_join_requests (
  request_id    uuid primary key default gen_random_uuid(),
  committee_id  uuid not null references public.committees(committee_id) on delete cascade,
  user_id       uuid not null references public.users(user_id) on delete cascade,
  requester_name text,
  status        text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at    timestamptz not null default now(),
  decided_at    timestamptz,
  decided_by    uuid references public.users(user_id),
  unique (committee_id, user_id)
);
alter table public.committee_join_requests enable row level security;

drop policy if exists jr_own on public.committee_join_requests;
create policy jr_own on public.committee_join_requests for all
  using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists jr_staff on public.committee_join_requests;
create policy jr_staff on public.committee_join_requests for all
  using (public.is_committee_staff(committee_id) or public.is_super_user())
  with check (public.is_committee_staff(committee_id) or public.is_super_user());

-- Descubrir comités (cualquier usuario autenticado), con el estado del vecino.
create or replace function public.discover_committees(p_state text default null, p_search text default null)
returns table(committee_id uuid, name text, state text, municipality text, locality text,
              is_verified boolean, member_status text)
language sql stable security definer set search_path = public as $$
  select c.committee_id, c.name, c.state, c.municipality, c.locality, c.is_verified,
    case
      when exists (select 1 from public.committee_members m
                   where m.committee_id = c.committee_id and m.user_id = auth.uid()) then 'member'
      when exists (select 1 from public.committee_join_requests r
                   where r.committee_id = c.committee_id and r.user_id = auth.uid() and r.status = 'pending') then 'pending'
      else 'none'
    end as member_status
  from public.committees c
  where c.is_active
    and (p_state is null or p_state = '' or c.state = p_state)
    and (p_search is null or p_search = ''
         or c.name ilike '%' || p_search || '%'
         or coalesce(c.municipality, '') ilike '%' || p_search || '%'
         or coalesce(c.locality, '') ilike '%' || p_search || '%')
  order by c.is_verified desc, c.name;
$$;
revoke execute on function public.discover_committees(text, text) from public, anon;
grant execute on function public.discover_committees(text, text) to authenticated;

-- Al solicitar: notifica al staff del comité.
create or replace function public.notify_join_requested() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.notifications (user_id, committee_id, type, title, description, data)
  select r.u, new.committee_id, 'join_requested', 'Solicitud para unirse',
         coalesce(new.requester_name, 'Un vecino') || ' quiere unirse a tu comité.',
         jsonb_build_object('request_id', new.request_id, 'user_id', new.user_id)
  from (
    select admin_id as u from public.committees where committee_id = new.committee_id
    union
    select user_id from public.committee_roles where committee_id = new.committee_id and role::text in ('admin','vocal')
  ) r where r.u is not null;
  return new;
end; $$;
drop trigger if exists trg_notify_join_requested on public.committee_join_requests;
create trigger trg_notify_join_requested after insert on public.committee_join_requests
  for each row execute function public.notify_join_requested();

-- Al decidir: notifica al vecino y, si se aprueba, lo agrega al padrón.
create or replace function public.handle_join_decision() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status and new.status in ('approved','rejected') then
    insert into public.notifications (user_id, committee_id, type, title, description)
    values (
      new.user_id, new.committee_id,
      (case when new.status='approved' then 'join_approved' else 'join_rejected' end)::public.notification_type,
      case when new.status='approved' then 'Solicitud aprobada' else 'Solicitud rechazada' end,
      case when new.status='approved'
           then 'Ya eres miembro del comité. Aparecerá en tu lista.'
           else 'Tu solicitud para unirte al comité fue rechazada.' end
    );
    if new.status = 'approved' and not exists (
      select 1 from public.committee_members m
      where m.committee_id = new.committee_id and m.user_id = new.user_id
    ) then
      insert into public.committee_members (committee_id, user_id, name, service_number)
      select new.committee_id, new.user_id,
             coalesce(new.requester_name, u.name, 'Vecino'),
             coalesce((select max(service_number) from public.committee_members
                       where committee_id = new.committee_id), 0) + 1
      from public.users u where u.user_id = new.user_id;
    end if;
  end if;
  return new;
end; $$;
drop trigger if exists trg_handle_join_decision on public.committee_join_requests;
create trigger trg_handle_join_decision after update on public.committee_join_requests
  for each row execute function public.handle_join_decision();
