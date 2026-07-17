// Enumeraciones del dominio de AguaAdmin.
//
// Los `value` en snake_case coinciden con los ENUM de Postgres definidos en
// ANALISIS_ARQUITECTURA_MVP.md §3, para que el mapeo a/desde Supabase sea
// directo (sin tablas de traducción).

/// Rol de un usuario dentro de un comité. Ver CLAUDE.md > Roles.
enum UserRole {
  admin('admin'), // Tesorero: dueño del comité, ve todo.
  vocal('vocal'), // Colector: registra pagos, ve avisos. No ve finanzas.
  member('member'); // Vecino: solo su cuenta.

  const UserRole(this.value);
  final String value;

  static UserRole fromValue(String value) =>
      UserRole.values.firstWhere((r) => r.value == value, orElse: () => UserRole.member);

  /// Etiqueta en español mexicano para mostrar en UI (lenguaje humano).
  /// Ver glosario en CLAUDE.md: admin=Administrador, vocal=Auxiliar, member=Residente.
  String get label => switch (this) {
        UserRole.admin => 'Administrador',
        UserRole.vocal => 'Auxiliar',
        UserRole.member => 'Residente',
      };
}

/// Estado de revisión de la identidad (INE) de un usuario staff (tesorero/vocal).
/// Mapea al ENUM Postgres `identity_status`.
enum IdentityStatus {
  none('none'),
  pending('pending'),
  approved('approved'),
  rejected('rejected');

  const IdentityStatus(this.value);
  final String value;

  static IdentityStatus fromValue(String value) =>
      IdentityStatus.values.firstWhere((s) => s.value == value, orElse: () => IdentityStatus.none);

  String get label => switch (this) {
        IdentityStatus.none => 'Sin INE',
        IdentityStatus.pending => 'En revisión',
        IdentityStatus.approved => 'INE verificada',
        IdentityStatus.rejected => 'INE rechazada',
      };
}

/// Plan de suscripción del comité. Define el límite de tomas (`maxMembers`).
enum SubscriptionTier {
  free('free', 30),
  basic('basic', 150),
  standard('standard', 400),
  complete('complete', -1); // -1 = ilimitado

  const SubscriptionTier(this.value, this.maxMembers);
  final String value;
  final int maxMembers;

  bool get isUnlimited => maxMembers == -1;

  static SubscriptionTier fromValue(String value) =>
      SubscriptionTier.values.firstWhere((t) => t.value == value, orElse: () => SubscriptionTier.free);
}

/// Periodicidad de cobro de la cuota de renta (por residente).
///
/// Los `value` snake_case coinciden con el ENUM Postgres `billing_frequency`
/// (extendido en la migración 049). `quarterly` (Trimestral) se conserva por los
/// datos legados de El Agua a nivel comité, pero NO se ofrece al fijar cuotas de
/// renta: para eso está [rentalOptions] (las 7 del brief).
enum BillingFrequency {
  daily('daily'),
  weekly('weekly'),
  biweekly('biweekly'),
  monthly('monthly'),
  bimonthly('bimonthly'),
  quarterly('quarterly'),
  semiannual('semiannual'),
  annual('annual');

  const BillingFrequency(this.value);
  final String value;

  static BillingFrequency fromValue(String value) =>
      BillingFrequency.values.firstWhere((f) => f.value == value, orElse: () => BillingFrequency.monthly);

  /// Las 7 periodicidades que puede elegir un administrador para la renta
  /// (excluye la legada `quarterly`). Ver CLAUDE.md > Decisiones de producto.
  static const List<BillingFrequency> rentalOptions = [
    daily,
    weekly,
    biweekly,
    monthly,
    bimonthly,
    semiannual,
    annual,
  ];

  String get label => switch (this) {
        BillingFrequency.daily => 'Diaria',
        BillingFrequency.weekly => 'Semanal',
        BillingFrequency.biweekly => 'Quincenal',
        BillingFrequency.monthly => 'Mensual',
        BillingFrequency.bimonthly => 'Bimestral',
        BillingFrequency.quarterly => 'Trimestral',
        BillingFrequency.semiannual => 'Semestral',
        BillingFrequency.annual => 'Anual',
      };

  /// Avanza [from] un periodo, igual que el helper `add_billing_period` del
  /// backend (migración 055): los saltos por mes recortan al fin de mes
  /// (31-ene → 28/29-feb). Lo usa la UI para previsualizar el próximo vencimiento.
  DateTime nextDate(DateTime from) => switch (this) {
        BillingFrequency.daily => from.add(const Duration(days: 1)),
        BillingFrequency.weekly => from.add(const Duration(days: 7)),
        BillingFrequency.biweekly => from.add(const Duration(days: 14)),
        BillingFrequency.monthly => _addMonths(from, 1),
        BillingFrequency.bimonthly => _addMonths(from, 2),
        BillingFrequency.quarterly => _addMonths(from, 3),
        BillingFrequency.semiannual => _addMonths(from, 6),
        BillingFrequency.annual => _addMonths(from, 12),
      };
}

/// Suma [months] meses a [d] recortando el día al último del mes destino
/// (para igualar el comportamiento de `+ interval 'N months'` de Postgres).
DateTime _addMonths(DateTime d, int months) {
  final total = d.month - 1 + months;
  final year = d.year + total ~/ 12;
  final month = total % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day; // día 0 del mes siguiente
  final day = d.day < lastDay ? d.day : lastDay;
  return DateTime(year, month, day);
}

/// Estado de un vecino respecto a sus pagos.
enum MemberStatus {
  active('active'),
  inactive('inactive'),
  delinquent('delinquent');

  const MemberStatus(this.value);
  final String value;

  static MemberStatus fromValue(String value) =>
      MemberStatus.values.firstWhere((s) => s.value == value, orElse: () => MemberStatus.active);
}

/// Tipo de inmueble: define el vocabulario de UI (renta vs. cuota de
/// mantenimiento) vía [CommitteeVocab]. Mapea al ENUM Postgres `property_kind`
/// (migración 068).
enum PropertyKind {
  rental('rental'), // Casero-inquilino: cobra renta.
  residential('residential'); // Admin de residencial: cobra cuota de mantenimiento.

  const PropertyKind(this.value);
  final String value;

  static PropertyKind fromValue(String value) =>
      PropertyKind.values.firstWhere((k) => k.value == value, orElse: () => PropertyKind.rental);

  String get label => switch (this) {
        PropertyKind.rental => 'Renta (casero e inquilinos)',
        PropertyKind.residential => 'Residencial (cuotas de mantenimiento)',
      };
}
