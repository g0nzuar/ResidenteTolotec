-- FIX 403 al subir/leer contratos: dentro del EXISTS sobre committee_members,
-- el `name` sin calificar de storage.foldername(name) se resolvió a cm.name (el
-- nombre del residente) en vez de objects.name (la ruta del archivo), por lo que
-- la carpeta nunca coincidía con member_id y TODA operación devolvía 403.
-- Se recrean las 4 políticas con `objects.name` calificado. Se conserva el
-- estado vigente: sin candado INE (migr. 060) y con candado de congelado
-- committee_frozen para escrituras (migr. 063).

drop policy if exists contracts_staff_upload on storage.objects;
create policy contracts_staff_upload on storage.objects for insert to authenticated
  with check (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(objects.name))[1]
        and ((public.is_committee_staff(cm.committee_id) and not public.committee_frozen(cm.committee_id))
             or (select public.is_super_user()))
    )
  );

drop policy if exists contracts_read on storage.objects;
create policy contracts_read on storage.objects for select to authenticated
  using (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(objects.name))[1]
        and (public.is_committee_staff(cm.committee_id)
             or cm.user_id = (select auth.uid())
             or public.is_super_user())
    )
  );

drop policy if exists contracts_staff_update_obj on storage.objects;
create policy contracts_staff_update_obj on storage.objects for update to authenticated
  using (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(objects.name))[1]
        and ((public.is_committee_staff(cm.committee_id) and not public.committee_frozen(cm.committee_id))
             or (select public.is_super_user()))
    )
  );

drop policy if exists contracts_staff_delete_obj on storage.objects;
create policy contracts_staff_delete_obj on storage.objects for delete to authenticated
  using (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(objects.name))[1]
        and ((public.is_committee_staff(cm.committee_id) and not public.committee_frozen(cm.committee_id))
             or (select public.is_super_user()))
    )
  );
