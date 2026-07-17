-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260629020341.
-- Habilita Supabase Realtime (websocket, sin Firebase) para las tablas cuyo
-- cambio debe reflejarse al instante en la app abierta. RLS sigue aplicando:
-- cada suscriptor solo recibe las filas que su política le permite leer.
do $$
declare
  t text;
begin
  foreach t in array array['notifications','anomaly_reports','announcements','payments']
  loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;
