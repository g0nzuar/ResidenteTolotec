-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629170707.
-- Notifica a TODOS los super usuarios.
create or replace function public.notify_super_users(
  p_type public.notification_type, p_title text, p_desc text, p_data jsonb
) returns void language plpgsql security definer set search_path = public as $$
begin
  insert into public.notifications (user_id, type, title, description, data)
  select u.user_id, p_type, p_title, p_desc, p_data
  from public.users u where u.is_super_user = true;
end; $$;
revoke execute on function public.notify_super_users(public.notification_type, text, text, jsonb)
  from public, anon, authenticated;

-- INE: pendiente -> super; aprobada/rechazada -> el propio usuario.
create or replace function public.notify_ine_status() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.ine_status is distinct from old.ine_status then
    if new.ine_status = 'pending' then
      perform public.notify_super_users(
        'ine_submitted', 'INE por revisar',
        coalesce(new.name, 'Un usuario') || ' subió su INE para verificación.',
        jsonb_build_object('user_id', new.user_id));
    elsif new.ine_status = 'approved' then
      insert into public.notifications (user_id, type, title, description)
      values (new.user_id, 'ine_approved', 'INE verificada',
        'Tu identidad fue verificada. Ya puedes usar la app con normalidad.');
    elsif new.ine_status = 'rejected' then
      insert into public.notifications (user_id, type, title, description)
      values (new.user_id, 'ine_rejected', 'INE rechazada',
        coalesce('Motivo: ' || new.ine_reject_reason, 'Tu INE fue rechazada. Vuelve a subirla.'));
    end if;
  end if;
  return new;
end; $$;
drop trigger if exists trg_notify_ine_status on public.users;
create trigger trg_notify_ine_status after update on public.users
  for each row execute function public.notify_ine_status();

-- Comité: creado sin verificar -> super; verificado -> cada miembro con cuenta.
create or replace function public.notify_committee_verification() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' and new.is_verified = false then
    perform public.notify_super_users(
      'committee_pending', 'Comité por aprobar',
      'El comité "' || new.name || '" está pendiente de verificación.',
      jsonb_build_object('committee_id', new.committee_id));
  elsif tg_op = 'UPDATE' and new.is_verified = true and old.is_verified = false then
    insert into public.notifications (user_id, type, title, description, committee_id)
    select cm.user_id, 'committee_verified', 'Comité verificado',
           'Tu comité "' || new.name || '" fue verificado por El Agua.', new.committee_id
    from public.committee_members cm
    where cm.committee_id = new.committee_id and cm.user_id is not null;
  end if;
  return new;
end; $$;
drop trigger if exists trg_notify_committee_verification on public.committees;
create trigger trg_notify_committee_verification after insert or update on public.committees
  for each row execute function public.notify_committee_verification();
