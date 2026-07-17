-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260627021311.
-- announcements: avisos a la comunidad (tesorero o vocal) → dashboard vecino.
create table announcements (
  announcement_id uuid primary key default gen_random_uuid(),
  committee_id uuid not null references committees(committee_id) on delete cascade,
  title varchar not null,
  content text not null,
  created_by_id uuid not null references users(user_id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  is_active boolean not null default true,
  expires_at timestamptz
);

-- notifications: alertas por usuario (acuse, cambio de tarifa, avisos, pagos).
create table notifications (
  notification_id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users(user_id) on delete cascade,
  type notification_type not null,
  title varchar not null,
  description text,
  data jsonb,
  is_read boolean not null default false,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

-- tariff_history: auditoría de cambios de tarifa/periodicidad.
create table tariff_history (
  tariff_history_id uuid primary key default gen_random_uuid(),
  committee_id uuid not null references committees(committee_id) on delete cascade,
  old_amount numeric(10,2),
  new_amount numeric(10,2),
  old_frequency varchar,
  new_frequency varchar,
  changed_by_id uuid not null references users(user_id) on delete restrict,
  effective_date date,
  created_at timestamptz not null default now()
);

create index idx_announcements_committee on announcements(committee_id);
create index idx_notifications_user on notifications(user_id, is_read);
create index idx_tariff_committee on tariff_history(committee_id);
