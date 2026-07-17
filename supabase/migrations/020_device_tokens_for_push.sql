-- Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 20260628191603.
-- Tokens de dispositivo para notificaciones push (FCM). Cada usuario registra
-- el token de su(s) dispositivo(s); un servicio server-side los usará para
-- enviar el push al insertarse una notificación. Listo para cuando se configure
-- el proyecto Firebase.
create table if not exists public.device_tokens (
  user_id uuid not null references public.users(user_id) on delete cascade,
  token text not null,
  platform text not null default 'android',
  updated_at timestamptz not null default now(),
  primary key (user_id, token)
);

alter table public.device_tokens enable row level security;

create policy device_tokens_own on public.device_tokens
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

grant select, insert, update, delete on public.device_tokens to authenticated;
