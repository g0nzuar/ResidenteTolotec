-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629225613.
-- ⚠️ NO APLICAR EN INQUILINO TOLOTEC: el modelo nuevo es 1 administrador : N
--    inmuebles. Esta migración impuso el 1:1 tesorero-comité de El Agua.
--    Se conserva el archivo como referencia; al preparar el proyecto nuevo hay
--    que SALTARLA (o aplicar solo las políticas SIN el unique y SIN el
--    "not exists" del insert). Ver docs/SETUP_BACKEND.md.
-- Un tesorero = un solo comité (1:1).
alter table public.committees add constraint committees_one_per_admin unique (admin_id);

-- Reemplaza la política única ALL por INSERT/UPDATE/DELETE separadas.
drop policy if exists committees_admin_write on public.committees;

-- Crear: solo si el tesorero NO tiene ya un comité (o super usuario).
create policy committees_admin_insert on public.committees for insert
  with check (
    (admin_id = auth.uid() and public.ine_approved()
      and not exists (select 1 from public.committees c2 where c2.admin_id = auth.uid()))
    or public.is_super_user()
  );

-- Editar: el dueño (con INE aprobada) o super. No puede cambiar de dueño.
create policy committees_admin_update on public.committees for update
  using ((admin_id = auth.uid() and public.ine_approved()) or public.is_super_user())
  with check ((admin_id = auth.uid() and public.ine_approved()) or public.is_super_user());

-- Borrar: solo el super usuario (el tesorero no puede eliminar su comité).
create policy committees_super_delete on public.committees for delete
  using (public.is_super_user());
