-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260628150742.
-- Corrige 013: min(uuid) no existe en Postgres; se toma el comité con limit 1.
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
    select count(*) into v_match_count
    from public.committee_members
    where lower(email) = lower(new.email) and user_id is null;
  end if;

  if v_match_count > 0 then
    select committee_id into v_committee
    from public.committee_members
    where lower(email) = lower(new.email) and user_id is null
    limit 1;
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
    v_committee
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
