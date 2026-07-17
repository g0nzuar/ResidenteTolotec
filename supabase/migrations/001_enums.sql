-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260627021219.
-- ENUMs del dominio AguaAdmin (coinciden con los `value` de los modelos Dart).
create type user_role as enum ('admin', 'vocal', 'member');
create type subscription_tier as enum ('free', 'basic', 'standard', 'complete');
create type billing_frequency as enum ('monthly', 'bimonthly', 'quarterly');
create type member_status as enum ('active', 'inactive', 'delinquent');
create type payment_method as enum ('cash', 'transfer', 'check');
create type expense_category as enum ('chlorine', 'electricity', 'maintenance', 'labor', 'other');
create type committee_role_type as enum ('admin', 'vocal', 'viewer');
create type sent_via as enum ('whatsapp', 'email', 'downloaded');
create type notification_type as enum ('payment_received', 'tariff_changed', 'new_announcement', 'payment_pending', 'receipt_acknowledged');
