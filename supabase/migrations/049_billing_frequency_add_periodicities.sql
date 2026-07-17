-- Inquilino Tolotec — Fase 1(b), delta de dominio.
-- La cuota de renta es POR HABITANTE con 7 periodicidades (brief: Diaria, Semanal,
-- Quincenal, Mensual, Bimestral, Semestral, Anual). El enum `billing_frequency`
-- heredado de El Agua solo traía {monthly, bimonthly, quarterly} (a nivel comité).
-- Aquí se EXTIENDE con los valores faltantes; `quarterly` (Trimestral) se conserva
-- por compatibilidad aunque el nuevo alta de cuota no lo ofrezca.
--
-- Se aplica en su propia migración (transacción aparte) porque un valor de enum
-- recién agregado no puede USARSE en la misma transacción que lo crea. Los DEFAULTs
-- y funciones que usan estos valores viven en migraciones posteriores.
alter type public.billing_frequency add value if not exists 'daily';
alter type public.billing_frequency add value if not exists 'weekly';
alter type public.billing_frequency add value if not exists 'biweekly';
alter type public.billing_frequency add value if not exists 'semiannual';
alter type public.billing_frequency add value if not exists 'annual';
