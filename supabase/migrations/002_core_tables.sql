-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260627021236.
-- users: tesoreros, vocales, vecinos y super usuario. Auth por PIN (custom).
create table users (
  user_id uuid primary key default gen_random_uuid(),
  phone varchar not null unique,
  pin_hash varchar not null,
  email varchar,
  name varchar not null,
  photo_url varchar,
  role_default user_role not null default 'member',
  active_committee_id uuid,
  is_super_user boolean not null default false,
  created_at timestamptz not null default now(),
  last_login timestamptz,
  data_exported_at timestamptz
);

-- committees: un tesorero (admin_id) puede tener varios comités (multi-tenant).
create table committees (
  committee_id uuid primary key default gen_random_uuid(),
  name varchar not null,
  location varchar,
  admin_id uuid not null references users(user_id) on delete restrict,
  tariff_per_month numeric(10,2) not null default 0,
  billing_frequency billing_frequency not null default 'monthly',
  bank_account varchar,
  emergency_contact varchar,
  subscription_tier subscription_tier not null default 'free',
  max_members int not null default 30,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- FK circular: el comité activo del usuario (se agrega tras crear committees).
alter table users
  add constraint users_active_committee_fk
  foreign key (active_committee_id) references committees(committee_id) on delete set null;

-- committee_members: vecino/toma. user_id liga (opcional) a su cuenta de app.
create table committee_members (
  member_id uuid primary key default gen_random_uuid(),
  committee_id uuid not null references committees(committee_id) on delete cascade,
  user_id uuid references users(user_id) on delete set null,
  name varchar not null,
  service_number int not null,
  address varchar,
  phone varchar,
  email varchar,
  status member_status not null default 'active',
  debt_current_month numeric(10,2) not null default 0,
  debt_total numeric(10,2) not null default 0,
  months_past_due int not null default 0,
  date_joined timestamptz not null default now(),
  date_suspended timestamptz,
  unique (committee_id, service_number)
);

create index idx_committees_admin on committees(admin_id);
create index idx_members_committee on committee_members(committee_id);
create index idx_members_user on committee_members(user_id);
