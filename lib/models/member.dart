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
    this.billingAmount,
    this.billingFrequency,
    this.nextDueDate,
    this.billingEndDate,
    this.roomId,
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

  // ---- Cuota de renta POR HABITANTE (migraciones 049-050/055) ----

  /// Monto de la cuota de renta. Null = aún sin cuota configurada.
  final double? billingAmount;

  /// Periodicidad de la cuota. Null cuando no hay cuota.
  final BillingFrequency? billingFrequency;

  /// Próximo vencimiento (fecha calendario). El backend lo recorre al registrar
  /// un pago; la app lo muestra en el inicio del residente.
  final DateTime? nextDueDate;

  /// Fin de contrato opcional: tras esta fecha se dejan de generar recordatorios.
  final DateTime? billingEndDate;

  /// Habitación/unidad asignada (fk a `rooms`). Null = sin asignar.
  final String? roomId;

  /// `true` cuando el residente ya tiene cuota configurada.
  bool get hasBilling => billingAmount != null && billingFrequency != null;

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
    double? billingAmount,
    BillingFrequency? billingFrequency,
    DateTime? nextDueDate,
    DateTime? billingEndDate,
    String? roomId,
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
      billingAmount: billingAmount ?? this.billingAmount,
      billingFrequency: billingFrequency ?? this.billingFrequency,
      nextDueDate: nextDueDate ?? this.nextDueDate,
      billingEndDate: billingEndDate ?? this.billingEndDate,
      roomId: roomId ?? this.roomId,
    );
  }

  /// Copia con la habitación asignada, o SIN asignar si es null (a diferencia de
  /// [copyWith], permite poner `roomId` en null). Se persiste con `update`.
  Member withRoom(String? roomId) => Member(
        id: id,
        committeeId: committeeId,
        name: name,
        serviceNumber: serviceNumber,
        address: address,
        phone: phone,
        email: email,
        status: status,
        debtTotal: debtTotal,
        monthsPastDue: monthsPastDue,
        dateJoined: dateJoined,
        billingAmount: billingAmount,
        billingFrequency: billingFrequency,
        nextDueDate: nextDueDate,
        billingEndDate: billingEndDate,
        roomId: roomId,
      );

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
        billingAmount: (json['billing_amount'] as num?)?.toDouble(),
        billingFrequency: json['billing_frequency'] is String
            ? BillingFrequency.fromValue(json['billing_frequency'] as String)
            : null,
        nextDueDate: _parseDate(json['next_due_date']),
        billingEndDate: _parseDate(json['billing_end_date']),
        roomId: json['room_id'] as String?,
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
        'billing_amount': billingAmount,
        'billing_frequency': billingFrequency?.value,
        // Fechas de calendario (columna `date`): se guardan SIN zona horaria para
        // no correrse un día en offsets negativos como México.
        'next_due_date': _dateOnly(nextDueDate),
        'billing_end_date': _dateOnly(billingEndDate),
        'room_id': roomId,
      };
}

/// Parsea una fecha 'YYYY-MM-DD' (o ISO) a DateTime; null si no aplica.
DateTime? _parseDate(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Formatea una fecha de calendario como 'YYYY-MM-DD' (sin hora ni zona).
String? _dateOnly(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
