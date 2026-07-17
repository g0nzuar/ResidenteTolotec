-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260702022850
-- (nombre original: p3_covering_indexes_for_foreign_keys).
-- P3: covering indexes for unindexed foreign keys (24)
create index if not exists idx_announcement_reads_user on public.announcement_reads (user_id);
create index if not exists idx_announcements_created_by on public.announcements (created_by_id);
create index if not exists idx_anomaly_reports_attended_by on public.anomaly_reports (attended_by_id);
create index if not exists idx_anomaly_reports_committee on public.anomaly_reports (committee_id);
create index if not exists idx_anomaly_reports_created_by on public.anomaly_reports (created_by_id);
create index if not exists idx_anomaly_reports_member on public.anomaly_reports (member_id);
create index if not exists idx_committee_join_requests_decided_by on public.committee_join_requests (decided_by);
create index if not exists idx_committee_join_requests_user on public.committee_join_requests (user_id);
create index if not exists idx_committee_roles_assigned_by on public.committee_roles (assigned_by_id);
create index if not exists idx_committees_verified_by on public.committees (verified_by);
create index if not exists idx_expenses_registered_by on public.expenses (registered_by_id);
create index if not exists idx_legal_documents_updated_by on public.legal_documents (updated_by);
create index if not exists idx_meeting_attendance_member on public.meeting_attendance (member_id);
create index if not exists idx_meetings_committee on public.meetings (committee_id);
create index if not exists idx_meetings_created_by on public.meetings (created_by_id);
create index if not exists idx_notifications_committee on public.notifications (committee_id);
create index if not exists idx_payments_cancelled_by on public.payments (cancelled_by_id);
create index if not exists idx_payments_registered_by on public.payments (registered_by_id);
create index if not exists idx_receipts_acknowledged_by on public.receipts (acknowledged_by_id);
create index if not exists idx_receipts_committee on public.receipts (committee_id);
create index if not exists idx_receipts_issued_by_admin on public.receipts (issued_by_admin_id);
create index if not exists idx_tariff_history_changed_by on public.tariff_history (changed_by_id);
create index if not exists idx_users_active_committee on public.users (active_committee_id);
create index if not exists idx_users_ine_reviewed_by on public.users (ine_reviewed_by);
