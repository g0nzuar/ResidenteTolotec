-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260627040829.
-- La identidad la maneja Supabase Auth (auth.users). public.users guarda el
-- perfil (rol, foto) con el mismo id. El PIN/teléfono dejan de ser obligatorios.
alter table public.users alter column phone drop not null;
alter table public.users alter column pin_hash drop not null;
alter table public.users
  add constraint users_auth_fk foreign key (user_id) references auth.users(id) on delete cascade;

-- Al registrarse un usuario en Auth, se crea su fila de perfil automáticamente.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.users (user_id, name, email, role_default)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'name', ''),
    new.email,
    coalesce((new.raw_user_meta_data->>'role_default')::user_role, 'admin')
  )
  on conflict (user_id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Helpers para RLS (SECURITY DEFINER = no recursión sobre las mismas tablas).
create or replace function public.is_super_user()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select is_super_user from public.users where user_id = auth.uid()), false);
$$;

create or replace function public.is_committee_admin(cid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.committees where committee_id = cid and admin_id = auth.uid());
$$;

create or replace function public.is_committee_member(cid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select public.is_committee_admin(cid)
    or exists(select 1 from public.committee_members where committee_id = cid and user_id = auth.uid())
    or exists(select 1 from public.committee_roles  where committee_id = cid and user_id = auth.uid());
$$;
