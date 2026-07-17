-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260627021330.
-- RLS activado en todas las tablas. Sin políticas aún: el rol anon/publishable
-- queda sin acceso (deny-by-default). Las políticas por rol se agregan cuando se
-- decida la estrategia de auth con PIN (ver nota en CLAUDE.md / análisis §5).
alter table users enable row level security;
alter table committees enable row level security;
alter table committee_members enable row level security;
alter table payments enable row level security;
alter table expenses enable row level security;
alter table committee_roles enable row level security;
alter table receipts enable row level security;
alter table announcements enable row level security;
alter table notifications enable row level security;
alter table tariff_history enable row level security;
