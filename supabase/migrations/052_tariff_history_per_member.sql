-- Inquilino Tolotec — Fase 1(b), delta de dominio.
-- La cuota ahora es por habitante, así que su historial también. Se REUSA la tabla
-- `tariff_history` (patrón heredado) agregando `member_id`: cuando está presente, el
-- cambio es de la cuota de ESE habitante; cuando es NULL, es el cambio legado a nivel
-- inmueble. La notificación se ajusta para avisar solo al habitante afectado.
alter table public.tariff_history
  add column if not exists member_id uuid references public.committee_members(member_id) on delete cascade;

comment on column public.tariff_history.member_id is
  'Habitante cuya cuota cambió. NULL = cambio legado a nivel inmueble.';

-- Índice de cobertura de la nueva FK (patrón P3 del backend original).
create index if not exists idx_tariff_history_member on public.tariff_history(member_id);

-- Notificación de cambio de cuota: por habitante si member_id está presente; si no,
-- comportamiento legado (a todos los habitantes con cuenta del inmueble).
create or replace function public.notify_tariff_changed()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_user uuid;
begin
  if new.member_id is not null then
    select user_id into v_user from committee_members where member_id = new.member_id;
    if v_user is not null then
      insert into notifications (user_id, committee_id, type, title, description, data)
      values (v_user, new.committee_id, 'tariff_changed', 'Cambió tu cuota',
        'Tu cuota de renta cambió a $' || trim(to_char(round(new.new_amount), 'FM999999990')) || '.',
        jsonb_build_object('tariff_history_id', new.tariff_history_id, 'member_id', new.member_id));
    end if;
  else
    insert into notifications (user_id, committee_id, type, title, description, data)
    select cm.user_id, new.committee_id, 'tariff_changed', 'Cambió la cuota',
      'La cuota cambió a $' || trim(to_char(round(new.new_amount), 'FM999999990')) || '.',
      jsonb_build_object('tariff_history_id', new.tariff_history_id)
    from committee_members cm
    where cm.committee_id = new.committee_id and cm.user_id is not null;
  end if;
  return new;
end; $$;

revoke all on function public.notify_tariff_changed() from public, anon, authenticated;
