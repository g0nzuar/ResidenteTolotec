-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260627021256.
-- payments: audit trail inmutable (no se borran, solo se anulan). synced_at = offline.
create table payments (
  payment_id uuid primary key default gen_random_uuid(),
  committee_id uuid not null references committees(committee_id) on delete cascade,
  member_id uuid not null references committee_members(member_id) on delete restrict,
  amount numeric(10,2) not null,
  payment_date date not null,
  payment_time time,
  month_covered varchar(7) not null,
  registered_by_id uuid not null references users(user_id) on delete restrict,
  payment_method payment_method not null default 'cash',
  receipt_number varchar,
  notes varchar,
  is_cancelled boolean not null default false,
  cancellation_reason varchar,
  cancelled_by_id uuid references users(user_id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  synced_at timestamptz
);

-- expenses: gastos del comité (cloro, luz, etc.) para el reporte de asamblea.
create table expenses (
  expense_id uuid primary key default gen_random_uuid(),
  committee_id uuid not null references committees(committee_id) on delete cascade,
  category expense_category not null default 'other',
  description varchar not null,
  amount numeric(10,2) not null,
  expense_date date not null,
  registered_by_id uuid not null references users(user_id) on delete restrict,
  receipt_file_url varchar,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- committee_roles: permisos por usuario y comité (admin/vocal/viewer).
create table committee_roles (
  role_id uuid primary key default gen_random_uuid(),
  committee_id uuid not null references committees(committee_id) on delete cascade,
  user_id uuid not null references users(user_id) on delete cascade,
  role committee_role_type not null,
  can_register_payments boolean not null default false,
  can_edit_members boolean not null default false,
  can_view_reports boolean not null default false,
  can_manage_expenses boolean not null default false,
  can_manage_roles boolean not null default false,
  assigned_at timestamptz not null default now(),
  assigned_by_id uuid references users(user_id) on delete set null,
  unique (committee_id, user_id)
);

-- receipts: recibo por pago. Muestra admin emisor, descripción, detalles + acuse.
create table receipts (
  receipt_id uuid primary key default gen_random_uuid(),
  payment_id uuid not null references payments(payment_id) on delete cascade,
  committee_id uuid not null references committees(committee_id) on delete cascade,
  member_id uuid not null references committee_members(member_id) on delete restrict,
  issued_by_admin_id uuid not null references users(user_id) on delete restrict,
  description varchar,
  details text,
  pdf_url varchar,
  generated_at timestamptz not null default now(),
  sent_via sent_via,
  sent_at timestamptz,
  acknowledged_at timestamptz,
  acknowledged_by_id uuid references users(user_id) on delete set null
);

create index idx_payments_committee on payments(committee_id);
create index idx_payments_member on payments(member_id);
create index idx_payments_month on payments(committee_id, month_covered);
create index idx_expenses_committee on expenses(committee_id);
create index idx_roles_user on committee_roles(user_id);
create index idx_receipts_member on receipts(member_id);
create index idx_receipts_payment on receipts(payment_id);
