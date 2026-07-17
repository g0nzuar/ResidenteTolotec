-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629154644.
-- Evita que un usuario (no super) cambie campos sensibles de su propia fila vía
-- la API (RLS users_update_self permite la fila, pero no debe permitir estos
-- campos). El super usuario sí puede (aprobar INE, cambiar rol, etc.).
create or replace function public.protect_user_columns()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if public.is_super_user() then
    return new; -- el super puede cambiar todo (aprobar INE, rol, verificar, etc.)
  end if;

  -- Campos que solo el super puede modificar.
  new.is_super_user     := old.is_super_user;
  new.role_default      := old.role_default;
  new.ine_reviewed_by   := old.ine_reviewed_by;
  new.ine_reviewed_at   := old.ine_reviewed_at;
  new.ine_reject_reason := old.ine_reject_reason;

  if old.ine_status = 'approved' then
    -- INE aprobada = bloqueada: no se cambian imágenes ni estado.
    new.ine_front_path := old.ine_front_path;
    new.ine_back_path  := old.ine_back_path;
    new.ine_status     := old.ine_status;
  else
    -- El dueño solo puede mandar a revisión ('pending'); nunca auto-aprobarse.
    if new.ine_status not in ('none', 'pending') then
      new.ine_status := old.ine_status;
    end if;
  end if;

  return new;
end; $$;

drop trigger if exists trg_protect_user_columns on public.users;
create trigger trg_protect_user_columns
  before update on public.users
  for each row execute function public.protect_user_columns();

revoke execute on function public.protect_user_columns() from public, anon, authenticated;
