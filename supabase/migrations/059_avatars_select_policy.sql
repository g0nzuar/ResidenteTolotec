-- Fix: subir la foto de perfil fallaba con "new row violates row-level security
-- policy". El bucket `avatars` es público y tenía políticas INSERT/UPDATE/DELETE
-- pero NINGUNA de SELECT; el upload usa upsert, que necesita INSERT + SELECT +
-- UPDATE. Sin SELECT, el upsert rompe con error de RLS.
-- La lectura se limita a la CARPETA del propio usuario (como ine/contracts): es
-- lo único que el upsert necesita para ubicar el objeto existente. Las fotos se
-- siguen viendo por su URL pública (bucket público → el endpoint /public salta
-- RLS), así que no hace falta un SELECT amplio (evita el aviso de "listing").
drop policy if exists avatars_public_read on storage.objects;
drop policy if exists avatars_owner_select on storage.objects;
create policy avatars_owner_select on storage.objects for select to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (auth.uid())::text);
