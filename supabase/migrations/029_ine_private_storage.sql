-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629154414.
-- Bucket PRIVADO para las imágenes de INE del staff. Nadie público; solo el
-- dueño (su carpeta = user_id) y el super usuario pueden leerlas.
insert into storage.buckets (id, name, public) values ('ine', 'ine', false)
on conflict (id) do nothing;

-- Subir: dueño en su carpeta, solo mientras su INE NO esté aprobada (lock tras aprobación).
drop policy if exists ine_owner_insert on storage.objects;
create policy ine_owner_insert on storage.objects for insert to authenticated
  with check (
    bucket_id = 'ine'
    and (storage.foldername(name))[1] = auth.uid()::text
    and not public.ine_approved()
  );

-- Leer: el dueño su carpeta, o el super usuario cualquiera (para revisar).
drop policy if exists ine_owner_select on storage.objects;
create policy ine_owner_select on storage.objects for select to authenticated
  using (
    bucket_id = 'ine'
    and ((storage.foldername(name))[1] = auth.uid()::text or public.is_super_user())
  );

-- Reemplazar (upsert): dueño no aprobado, o super.
drop policy if exists ine_owner_update on storage.objects;
create policy ine_owner_update on storage.objects for update to authenticated
  using (
    bucket_id = 'ine'
    and (((storage.foldername(name))[1] = auth.uid()::text and not public.ine_approved()) or public.is_super_user())
  );

-- Borrar: dueño no aprobado, o super.
drop policy if exists ine_owner_delete on storage.objects;
create policy ine_owner_delete on storage.objects for delete to authenticated
  using (
    bucket_id = 'ine'
    and (((storage.foldername(name))[1] = auth.uid()::text and not public.ine_approved()) or public.is_super_user())
  );
