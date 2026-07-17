-- Catálogos editables por el Superadmin: formas de pago y categorías de gasto.
-- Antes eran ENUMs Postgres fijos (001_enums.sql); pasan a tablas para que el
-- Superadmin pueda agregar/editar/desactivar valores sin deploy. Se preserva el
-- `code` de texto actual como llave (en vez de un id subrogado) para que los
-- valores existentes en payments/expenses no requieran migración de datos.
--
-- "Eliminar" en la UI = desactivar (is_active=false), NUNCA delete real: un
-- delete rompería la FK de cualquier pago/gasto histórico que lo use (audit
-- trail inmutable, mismo principio que pagos que se anulan pero no se borran).

create table public.payment_methods (
  code text primary key,
  label text not null,
  sort_order int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

insert into public.payment_methods (code, label, sort_order) values
  ('cash', 'Efectivo', 0),
  ('transfer', 'Transferencia', 1),
  ('check', 'Cheque', 2);

create table public.expense_categories (
  code text primary key,
  label text not null,
  icon text,
  sort_order int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

insert into public.expense_categories (code, label, icon, sort_order) values
  ('chlorine', 'Cloro', 'science_outlined', 0),
  ('electricity', 'Electricidad', 'bolt_outlined', 1),
  ('maintenance', 'Mantenimiento', 'build_outlined', 2),
  ('labor', 'Fontanero / mano de obra', 'engineering_outlined', 3),
  ('other', 'Otro', 'receipt_long_outlined', 4);

-- Migrar las columnas de ENUM a texto + FK (preserva los valores existentes:
-- 'cash'/'transfer'/'check' y 'chlorine'/.../'other' ya coinciden con los codes).
alter table public.payments alter column payment_method type text;
alter table public.payments alter column payment_method set default 'cash';
alter table public.payments
  add constraint payments_payment_method_fkey
  foreign key (payment_method) references public.payment_methods(code);

alter table public.expenses alter column category type text;
alter table public.expenses alter column category set default 'other';
alter table public.expenses
  add constraint expenses_category_fkey
  foreign key (category) references public.expense_categories(code);

-- Los tipos ENUM ya no los usa ninguna columna: se eliminan para no dejar basura.
drop type if exists public.payment_method;
drop type if exists public.expense_category;

-- RLS: catálogo de lectura abierta a cualquier autenticado (no es dato
-- sensible); solo el Superadmin escribe/desactiva.
alter table public.payment_methods enable row level security;
alter table public.expense_categories enable row level security;

create policy payment_methods_select on public.payment_methods for select to authenticated
  using (true);
create policy payment_methods_super_write on public.payment_methods for all to authenticated
  using ((select public.is_super_user()))
  with check ((select public.is_super_user()));

create policy expense_categories_select on public.expense_categories for select to authenticated
  using (true);
create policy expense_categories_super_write on public.expense_categories for all to authenticated
  using ((select public.is_super_user()))
  with check ((select public.is_super_user()));

grant select on public.payment_methods, public.expense_categories to authenticated;
grant insert, update on public.payment_methods, public.expense_categories to authenticated;
