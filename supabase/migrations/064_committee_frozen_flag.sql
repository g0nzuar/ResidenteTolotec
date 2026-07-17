-- Inquilino Tolotec — bandera `frozen` desnormalizada en committees.
--
-- El auxiliar/habitante NO puede leer la fila `users` del administrador (RLS), así
-- que no puede saber por join si su inmueble está congelado. Se desnormaliza el
-- estado en `committees.frozen`, que cualquiera que pueda VER el inmueble lee. Un
-- trigger lo mantiene en sync con `users.suspended_at`. `committee_frozen(cid)`
-- pasa a leer esta columna (más rápido y legible por todos los roles).

alter table public.committees add column if not exists frozen boolean not null default false;

-- Backfill con el estado actual de suspensión de cada administrador.
update public.committees c
   set frozen = (u.suspended_at is not null)
  from public.users u
 where u.user_id = c.admin_id
   and c.frozen is distinct from (u.suspended_at is not null);

-- Mantener committees.frozen en sync al suspender/reactivar al administrador.
create or replace function public.sync_committee_frozen()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.suspended_at is distinct from old.suspended_at then
    update public.committees
       set frozen = (new.suspended_at is not null)
     where admin_id = new.user_id
       and frozen is distinct from (new.suspended_at is not null);
  end if;
  return new;
end; $$;
revoke all on function public.sync_committee_frozen() from public, anon, authenticated;

drop trigger if exists trg_sync_committee_frozen on public.users;
create trigger trg_sync_committee_frozen
  after update of suspended_at on public.users
  for each row execute function public.sync_committee_frozen();

-- committee_frozen ahora lee la columna desnormalizada (usado por las políticas RLS).
create or replace function public.committee_frozen(cid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select frozen from public.committees where committee_id = cid), false);
$$;
