import 'enums.dart';

/// Comité autónomo de agua. Corresponde a la tabla `committees`.
///
/// Un tesorero puede administrar varios comités (multi-tenant). La app no toca
/// dinero: `bankAccount` es solo informativo para los recibos/recordatorios.
class Committee {
  const Committee({
    required this.id,
    required this.name,
    required this.adminId,
    required this.tariffAmount,
    this.location,
    this.state,
    this.municipality,
    this.locality,
    this.billingFrequency = BillingFrequency.monthly,
    this.bankAccount,
    this.emergencyContact,
    this.subscriptionTier = SubscriptionTier.free,
    this.isActive = true,
    this.isVerified = false,
    this.verifiedAt,
    this.createdAt,
  });

  final String id;
  final String name;
  final String adminId;

  /// Cuota por periodo y por toma.
  final double tariffAmount;
  final String? location;

  /// Ubicación estructurada (para descubrir/filtrar comités por localidad).
  final String? state;
  final String? municipality;
  final String? locality;

  final BillingFrequency billingFrequency;
  final String? bankAccount;
  final String? emergencyContact;
  final SubscriptionTier subscriptionTier;
  final bool isActive;

  /// `true` cuando el super usuario verificó el comité. Hasta entonces, la app
  /// muestra la leyenda de "no verificado" a los vecinos y en el recibo.
  final bool isVerified;
  final DateTime? verifiedAt;
  final DateTime? createdAt;

  int get maxMembers => subscriptionTier.maxMembers;

  Committee copyWith({
    String? name,
    double? tariffAmount,
    String? location,
    String? state,
    String? municipality,
    String? locality,
    BillingFrequency? billingFrequency,
    String? bankAccount,
    String? emergencyContact,
    SubscriptionTier? subscriptionTier,
    bool? isActive,
    bool? isVerified,
    DateTime? verifiedAt,
  }) {
    return Committee(
      id: id,
      name: name ?? this.name,
      adminId: adminId,
      tariffAmount: tariffAmount ?? this.tariffAmount,
      location: location ?? this.location,
      state: state ?? this.state,
      municipality: municipality ?? this.municipality,
      locality: locality ?? this.locality,
      billingFrequency: billingFrequency ?? this.billingFrequency,
      bankAccount: bankAccount ?? this.bankAccount,
      emergencyContact: emergencyContact ?? this.emergencyContact,
      subscriptionTier: subscriptionTier ?? this.subscriptionTier,
      isActive: isActive ?? this.isActive,
      isVerified: isVerified ?? this.isVerified,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      createdAt: createdAt,
    );
  }

  factory Committee.fromJson(Map<String, dynamic> json) => Committee(
        id: json['committee_id'] as String,
        name: json['name'] as String,
        adminId: json['admin_id'] as String,
        tariffAmount: (json['tariff_per_month'] as num).toDouble(),
        location: json['location'] as String?,
        state: json['state'] as String?,
        municipality: json['municipality'] as String?,
        locality: json['locality'] as String?,
        billingFrequency: BillingFrequency.fromValue(json['billing_frequency'] as String? ?? 'monthly'),
        bankAccount: json['bank_account'] as String?,
        emergencyContact: json['emergency_contact'] as String?,
        subscriptionTier: SubscriptionTier.fromValue(json['subscription_tier'] as String? ?? 'free'),
        isActive: json['is_active'] as bool? ?? true,
        isVerified: json['is_verified'] as bool? ?? false,
        verifiedAt: value(json['verified_at']),
        createdAt: value(json['created_at']),
      );

  Map<String, dynamic> toJson() => {
        'committee_id': id,
        'name': name,
        'admin_id': adminId,
        'tariff_per_month': tariffAmount,
        'location': location,
        'state': state,
        'municipality': municipality,
        'locality': locality,
        'billing_frequency': billingFrequency.value,
        'bank_account': bankAccount,
        'emergency_contact': emergencyContact,
        'subscription_tier': subscriptionTier.value,
        'is_active': isActive,
        'created_at': createdAt?.toUtc().toIso8601String(),
      };

  static DateTime? value(Object? v) => v is String ? DateTime.tryParse(v) : null;
}
