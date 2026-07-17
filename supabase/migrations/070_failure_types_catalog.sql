-- Catálogo de tipos de desperfecto sugeridos (Superadmin). A diferencia de
-- payment_methods/expense_categories, `anomaly_reports.failure_type` ya es
-- texto libre (no ENUM) — este catálogo solo alimenta las sugerencias de la
-- UI; el residente puede seguir escribiendo un motivo libre ("Otro").
-- Por eso SÍ se puede borrar de verdad: no hay FK que dependa de esta tabla.

create table public.failure_types (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  sort_order int not null default 0,
  is_active boolean not null default true
);

insert into public.failure_types (name, sort_order) values
  ('Fuga de agua', 0),
  ('Falla eléctrica', 1),
  ('Plomería o drenaje', 2),
  ('Cerradura o puerta', 3),
  ('Humedad o moho', 4),
  ('Plaga', 5),
  ('Otro', 6);

alter table public.failure_types enable row level security;

create policy failure_types_select on public.failure_types for select to authenticated
  using (true);
create policy failure_types_super_write on public.failure_types for all to authenticated
  using ((select public.is_super_user()))
  with check ((select public.is_super_user()));

grant select, insert, update, delete on public.failure_types to authenticated;
