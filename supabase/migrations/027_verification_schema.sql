-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629154311.
-- Verificación anti-fraude: identidad del staff (INE) + comité verificado + textos legales.

-- Estado de revisión de identidad (INE) de un usuario staff.
do $$ begin
  create type public.identity_status as enum ('none','pending','approved','rejected');
exception when duplicate_object then null; end $$;

-- INE del usuario (solo aplica a tesorero/vocal). Las imágenes viven en un bucket
-- PRIVADO; aquí se guarda la ruta del objeto, no la imagen.
alter table public.users
  add column if not exists ine_front_path text,
  add column if not exists ine_back_path  text,
  add column if not exists ine_status public.identity_status not null default 'none',
  add column if not exists ine_reviewed_by uuid references public.users(user_id),
  add column if not exists ine_reviewed_at timestamptz,
  add column if not exists ine_reject_reason text;

-- Verificación del comité (la aprueba el super usuario).
alter table public.committees
  add column if not exists is_verified boolean not null default false,
  add column if not exists verified_by uuid references public.users(user_id),
  add column if not exists verified_at timestamptz;

-- Textos legales editables por el super usuario (Términos, Privacidad, Contrato).
create table if not exists public.legal_documents (
  doc_type   text primary key check (doc_type in ('terms','privacy','contract')),
  title      text not null default '',
  content    text not null default '',
  version    int  not null default 1,
  updated_at timestamptz not null default now(),
  updated_by uuid references public.users(user_id)
);

insert into public.legal_documents (doc_type, title, content) values
  ('terms',    'Términos de servicio', ''),
  ('privacy',  'Política de privacidad', ''),
  ('contract', 'Deslinde de responsabilidad', '')
on conflict (doc_type) do nothing;

alter table public.legal_documents enable row level security;
-- Lectura pública (se muestran en el registro, antes de iniciar sesión).
drop policy if exists legal_docs_read on public.legal_documents;
create policy legal_docs_read on public.legal_documents for select using (true);
drop policy if exists legal_docs_super_write on public.legal_documents;
create policy legal_docs_super_write on public.legal_documents
  for all using (public.is_super_user()) with check (public.is_super_user());

-- Aceptación de los textos por cada usuario (consentimiento con sello de tiempo).
create table if not exists public.legal_acceptances (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.users(user_id) on delete cascade,
  doc_type    text not null check (doc_type in ('terms','privacy','contract')),
  version     int  not null,
  accepted_at timestamptz not null default now()
);
create index if not exists idx_legal_acceptances_user on public.legal_acceptances(user_id);

alter table public.legal_acceptances enable row level security;
drop policy if exists legal_acc_own on public.legal_acceptances;
create policy legal_acc_own on public.legal_acceptances
  for all using (user_id = auth.uid() or public.is_super_user())
  with check (user_id = auth.uid() or public.is_super_user());
