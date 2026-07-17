-- Catálogo de HABITACIONES/unidades por inmueble (rentas). El administrador
-- define la lista de habitaciones de cada inmueble y asigna una a cada habitante
-- (committee_members.room_id). El habitante puede ver la suya.

create table if not exists public.rooms (
  room_id uuid primary key default gen_random_uuid(),
  committee_id uuid not null references public.committees(committee_id) on delete cascade,
  name text not null,
  created_at timestamptz not null default now()
);
create index if not exists idx_rooms_committee on public.rooms(committee_id);

-- Habitación asignada al habitante (opcional). Al borrar la habitación, la ficha
-- queda sin asignar (no se borra el habitante).
alter table public.committee_members
  add column if not exists room_id uuid references public.rooms(room_id) on delete set null;
create index if not exists idx_committee_members_room on public.committee_members(room_id);

alter table public.rooms enable row level security;

-- Staff (admin/vocal) con INE aprobada administra las habitaciones de su inmueble;
-- el super salta la regla. Mismo criterio que el padrón (migr. 028).
drop policy if exists rooms_staff_write on public.rooms;
create policy rooms_staff_write on public.rooms for all to authenticated
  using ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user())
  with check ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user());

-- Cualquier miembro del inmueble (incluido el habitante) puede LEER sus habitaciones.
drop policy if exists rooms_member_select on public.rooms;
create policy rooms_member_select on public.rooms for select to authenticated
  using (public.is_committee_member(committee_id) or public.is_super_user());

grant select, insert, update, delete on public.rooms to authenticated;

-- Realtime (por si la lista se ve en vivo); RLS aplica por suscriptor.
alter publication supabase_realtime add table public.rooms;
