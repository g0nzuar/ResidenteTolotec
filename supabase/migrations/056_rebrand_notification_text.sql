-- Rebranding de los TEXTOS de notificación que ve el usuario (adaptación de
-- rentas). Los tipos de enum NO cambian (committee_pending/committee_verified/
-- announcement_read); solo el title/description en español humano:
--   "Comité"  -> "Inmueble"
--   "vecino"  -> "habitante"
--   "El Agua" -> "Inquilino TOLOTEC"
-- Redefine las funciones al estado más reciente (la de comité incluye avisar al
-- administrador, como en la migr. 034). No toca notify_tariff_changed (migr. 052
-- ya la dejó por habitante).

-- Inmueble: creado sin verificar -> super; verificado -> cada habitante con
-- cuenta y el administrador.
create or replace function public.notify_committee_verification() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' and new.is_verified = false then
    perform public.notify_super_users(
      'committee_pending', 'Inmueble por aprobar',
      'El inmueble "' || new.name || '" está pendiente de verificación.',
      jsonb_build_object('committee_id', new.committee_id));
  elsif tg_op = 'UPDATE' and new.is_verified = true and old.is_verified = false then
    -- Habitantes del padrón con cuenta.
    insert into public.notifications (user_id, type, title, description, committee_id)
    select cm.user_id, 'committee_verified', 'Inmueble verificado',
           'Tu inmueble "' || new.name || '" fue verificado por Inquilino TOLOTEC.', new.committee_id
    from public.committee_members cm
    where cm.committee_id = new.committee_id and cm.user_id is not null;
    -- El administrador, si no está ya en el padrón.
    if new.admin_id is not null and not exists (
      select 1 from public.committee_members cm2
      where cm2.committee_id = new.committee_id and cm2.user_id = new.admin_id
    ) then
      insert into public.notifications (user_id, type, title, description, committee_id)
      values (new.admin_id, 'committee_verified', 'Inmueble verificado',
        'Tu inmueble "' || new.name || '" fue verificado por Inquilino TOLOTEC.', new.committee_id);
    end if;
  end if;
  return new;
end; $$;

-- Aviso leído -> avisa al administrador/auxiliar que lo creó (texto "habitante").
create or replace function public.notify_announcement_read()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_creator uuid; v_title text; v_reader text;
begin
  select created_by_id, title into v_creator, v_title
    from announcements where announcement_id = new.announcement_id;
  if v_creator is not null and v_creator <> new.user_id then
    select coalesce(name, 'Un habitante') into v_reader from users where user_id = new.user_id;
    insert into notifications (user_id, committee_id, type, title, description, data)
    values (v_creator, new.committee_id, 'announcement_read', 'Aviso leído',
      coalesce(v_reader, 'Un habitante') || ' vio: ' || coalesce(v_title, 'tu aviso'),
      jsonb_build_object('announcement_id', new.announcement_id, 'reader_id', new.user_id));
  end if;
  return new;
end; $$;

revoke all on function public.notify_announcement_read() from public, anon, authenticated;
