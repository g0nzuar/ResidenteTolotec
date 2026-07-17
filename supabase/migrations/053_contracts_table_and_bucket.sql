-- Inquilino Tolotec — Fase 1(b), delta de dominio.
-- Contrato firmado: el administrador sube 1+ IMÁGENES por habitante (no es firma
-- electrónica). Patrón análogo a INE: bucket PRIVADO + URLs firmadas + compresión en
-- cliente. El habitante dueño puede CONSULTAR su contrato; el staff del inmueble
-- escribe (con INE aprobada, igual que el resto de escrituras de staff).
create table if not exists public.contracts (
  contract_id    uuid primary key default gen_random_uuid(),
  committee_id   uuid not null references public.committees(committee_id) on delete cascade,
  member_id      uuid not null references public.committee_members(member_id) on delete cascade,
  storage_path   text not null,
  uploaded_by_id uuid references public.users(user_id) on delete set null,
  created_at     timestamptz not null default now()
);

-- Índices (incluye cobertura de FKs, patrón P3 del backend original).
create index if not exists idx_contracts_member      on public.contracts(member_id);
create index if not exists idx_contracts_committee    on public.contracts(committee_id);
create index if not exists idx_contracts_uploaded_by  on public.contracts(uploaded_by_id);

grant select, insert, update, delete on public.contracts to authenticated, service_role;

alter table public.contracts enable row level security;

-- SELECT: el staff del inmueble (helper set-based, escala), el habitante dueño, o el
-- super usuario. Una sola política permisiva por acción (patrón P1/P2/P5).
drop policy if exists contracts_select on public.contracts;
create policy contracts_select on public.contracts for select to authenticated
  using (
    committee_id in (select public.my_staff_committees())
    or member_id in (select public.my_member_ids())
    or (select public.is_super_user())
  );

-- Escritura: solo staff con INE aprobada (o super). Políticas separadas por acción.
drop policy if exists contracts_staff_insert on public.contracts;
create policy contracts_staff_insert on public.contracts for insert to authenticated
  with check ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user());

drop policy if exists contracts_staff_update on public.contracts;
create policy contracts_staff_update on public.contracts for update to authenticated
  using ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user())
  with check ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user());

drop policy if exists contracts_staff_delete on public.contracts;
create policy contracts_staff_delete on public.contracts for delete to authenticated
  using ((public.is_committee_staff(committee_id) and public.ine_approved()) or public.is_super_user());

-- ---------------------------------------------------------------------------
-- Bucket PRIVADO `contracts`. Carpeta = member_id (contracts/<member_id>/<archivo>).
insert into storage.buckets (id, name, public) values ('contracts', 'contracts', false)
on conflict (id) do nothing;

-- Subir: staff del inmueble dueño de esa ficha, con INE aprobada (o super).
drop policy if exists contracts_staff_upload on storage.objects;
create policy contracts_staff_upload on storage.objects for insert to authenticated
  with check (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(name))[1]
        and ((public.is_committee_staff(cm.committee_id) and public.ine_approved()) or public.is_super_user())
    )
  );

-- Leer: el staff del inmueble, el habitante dueño de la ficha, o el super.
drop policy if exists contracts_read on storage.objects;
create policy contracts_read on storage.objects for select to authenticated
  using (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(name))[1]
        and (public.is_committee_staff(cm.committee_id)
             or cm.user_id = (select auth.uid())
             or public.is_super_user())
    )
  );

-- Reemplazar (upsert): staff con INE aprobada (o super).
drop policy if exists contracts_staff_update_obj on storage.objects;
create policy contracts_staff_update_obj on storage.objects for update to authenticated
  using (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(name))[1]
        and ((public.is_committee_staff(cm.committee_id) and public.ine_approved()) or public.is_super_user())
    )
  );

-- Borrar: staff con INE aprobada (o super). Al reemplazar/eliminar contratos el
-- objeto de Storage se limpia (mismo criterio que INE al rechazar).
drop policy if exists contracts_staff_delete_obj on storage.objects;
create policy contracts_staff_delete_obj on storage.objects for delete to authenticated
  using (
    bucket_id = 'contracts'
    and exists (
      select 1 from public.committee_members cm
      where cm.member_id::text = (storage.foldername(name))[1]
        and ((public.is_committee_staff(cm.committee_id) and public.ine_approved()) or public.is_super_user())
    )
  );
