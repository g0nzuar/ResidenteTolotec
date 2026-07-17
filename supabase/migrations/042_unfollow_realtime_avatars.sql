-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629214507.
-- Unfollow: el vecino desvincula su cuenta del comité (conserva ficha/historial).
create or replace function public.leave_committee(cid uuid)
returns void language sql security definer set search_path = public as $$
  update public.committee_members set user_id = null
  where committee_id = cid and user_id = auth.uid();
$$;
revoke execute on function public.leave_committee(uuid) from public, anon;
grant execute on function public.leave_committee(uuid) to authenticated;

-- Realtime para badges/listas en vivo de solicitudes y reuniones.
alter publication supabase_realtime add table public.committee_join_requests;
alter publication supabase_realtime add table public.meetings;

-- Advisor: bucket público avatars no necesita política de listado (las URLs
-- públicas se sirven sin RLS). Quitarla evita listar todos los archivos.
drop policy if exists avatars_public_read on storage.objects;
