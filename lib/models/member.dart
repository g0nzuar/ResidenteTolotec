import 'enums.dart';

/// Vecino / toma de agua dentro de un comité. Tabla `committee_members`.
///
/// `monthsPastDue` y `debtTotal` se usan para la clasificación PAGADOS|MOROSOS
/// y la etiqueta "debe N meses" en la lista de vecinos.
class Member {
  const Member({
    required this.id,
    required this.committeeId,
    required this.name,
    required this.serviceNumber,
    this.address,
    this.phone,
    this.email,
    this.status = MemberStatus.active,
    this.debtTotal = 0,
    this.monthsPastDue = 0,
    this.dateJoined,
  });

  final String id;
  final String committeeId;
  final String name;

  /// Número de toma.
  final int serviceNumber;
  final String? address;
  final String? phone;
  final String? email;
  final MemberStatus status;
  final double debtTotal;
  final int monthsPastDue;
  final DateTime? dateJoined;

  bool get isDelinquent => monthsPastDue > 0;
  bool get isUpToDate => monthsPastDue == 0;

  /// Etiqueta humana para la UI, ej. "Al corriente" / "Debe 3 meses".
  String get debtLabel => monthsPastDue == 0
      ? 'Al corriente'
      : 'Debe $monthsPastDue ${monthsPastDue == 1 ? 'mes' : 'meses'}';

  Member copyWith({
    String? name,
    String? address,
    String? phone,
    String? email,
    MemberStatus? status,
    double? debtTotal,
    int? monthsPastDue,
  }) {
    return Member(
      id: id,
      committeeId: committeeId,
      name: name ?? this.name,
      serviceNumber: serviceNumber,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      status: status ?? this.status,
      debtTotal: debtTotal ?? this.debtTotal,
      monthsPastDue: monthsPastDue ?? this.monthsPastDue,
      dateJoined: dateJoined,
    );
  }

  factory Member.fromJson(Map<String, dynamic> json) => Member(
        id: json['member_id'] as String,
        committeeId: json['committee_id'] as String,
        name: json['name'] as String,
        serviceNumber: (json['service_number'] as num).toInt(),
        address: json['address'] as String?,
        phone: json['phone'] as String?,
        email: json['email'] as String?,
        status: MemberStatus.fromValue(json['status'] as String? ?? 'active'),
        debtTotal: (json['debt_total'] as num?)?.toDouble() ?? 0,
        monthsPastDue: (json['months_past_due'] as num?)?.toInt() ?? 0,
        dateJoined: json['date_joined'] is String ? DateTime.tryParse(json['date_joined'] as String) : null,
      );

  Map<String, dynamic> toJson() => {
        'member_id': id,
        'committee_id': committeeId,
        'name': name,
        'service_number': serviceNumber,
        'address': address,
        'phone': phone,
        'email': email,
        'status': status.value,
        'debt_total': debtTotal,
        'months_past_due': monthsPastDue,
        'date_joined': dateJoined?.toUtc().toIso8601String(),
      };
}
