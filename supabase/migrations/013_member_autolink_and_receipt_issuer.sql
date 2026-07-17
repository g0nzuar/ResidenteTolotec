-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260628144254.
-- Marca cuándo se invitó a un vecino a tener cuenta (con cuenta = invited_at not null hasta vincular).
alter table public.committee_members add column if not exists invited_at timestamptz;

-- Emisor del recibo, denormalizado, para mostrar "Expedido por: [Rol] [Nombre]".
alter table public.receipts add column if not exists issued_by_name varchar;
alter table public.receipts add column if not exists issued_by_role varchar;

-- AUTOVINCULACIÓN: al crear una cuenta, si hay fichas del padrón con ese correo
-- sin cuenta, se enganchan a la cuenta nueva (conserva historial) y el usuario
-- queda como vecino (member) de ese comité. Si no hay coincidencia, es un
-- tesorero nuevo (admin), como antes.
-- (Preparado para teléfono: cuando se habilite registro por teléfono, se puede
--  añadir una rama que haga match por committee_members.phone = new.phone.)
-- NOTA: esta versión tenía un bug (min(uuid) no existe); la corrige 016.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  v_match_count int := 0;
  v_committee uuid;
  v_role user_role;
begin
  if new.email is not null then
    select count(*), min(committee_id) into v_match_count, v_committee
    from public.committee_members
    where lower(email) = lower(new.email) and user_id is null;
  end if;

  if v_match_count > 0 then
    v_role := 'member';
  else
    v_role := coalesce((new.raw_user_meta_data->>'role_default')::user_role, 'admin');
  end if;

  insert into public.users (user_id, name, email, role_default, active_committee_id)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'name', ''),
    new.email,
    v_role,
    case when v_match_count > 0 then v_committee else null end
  )
  on conflict (user_id) do nothing;

  if v_match_count > 0 then
    update public.committee_members
    set user_id = new.id
    where lower(email) = lower(new.email) and user_id is null;
  end if;

  return new;
end;
$$;
