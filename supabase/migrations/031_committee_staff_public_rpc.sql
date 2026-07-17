-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629155336.
-- Datos PÚBLICOS del staff (tesorero/vocal) de un comité, para que un vecino del
-- mismo comité pueda verlos (nombre, foto, teléfono, rol y si su INE está
-- verificada). NO expone correo ni las rutas de la INE. Solo lo puede llamar un
-- miembro del comité (is_committee_member).
create or replace function public.committee_staff(cid uuid)
returns table(user_id uuid, name text, photo_url text, phone text, role text, ine_approved boolean)
language sql stable security definer set search_path = public as $$
  select distinct on (u.user_id)
         u.user_id, u.name, u.photo_url, u.phone, x.role,
         (u.ine_status = 'approved') as ine_approved
  from (
    select c.admin_id as uid, 'admin'::text as role
    from public.committees c where c.committee_id = cid
    union all
    select cr.user_id as uid, cr.role::text as role
    from public.committee_roles cr
    where cr.committee_id = cid and cr.role::text in ('admin','vocal')
  ) x
  join public.users u on u.user_id = x.uid
  where public.is_committee_member(cid) and x.uid is not null
  order by u.user_id, (x.role = 'admin') desc;
$$;
revoke execute on function public.committee_staff(uuid) from public, anon;
grant execute on function public.committee_staff(uuid) to authenticated;
