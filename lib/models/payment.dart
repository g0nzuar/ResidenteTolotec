/// Pago registrado. Tabla `payments`.
///
/// AUDIT TRAIL: los pagos no se borran. Para revertir uno se marca
/// `isCancelled = true` con `cancellationReason` y quién lo anuló. `syncedAt`
/// controla el estado offline (null = pendiente de sincronizar).
class Payment {
  const Payment({
    required this.id,
    required this.committeeId,
    required this.memberId,
    required this.amount,
    required this.paymentDate,
    required this.monthCovered,
    required this.registeredById,
    this.method = 'cash',
    this.notes,
    this.concept,
    this.isOneOff = false,
    this.isCancelled = false,
    this.cancellationReason,
    this.cancelledById,
    this.syncedAt,
  });

  final String id;
  final String committeeId;
  final String memberId;
  final double amount;
  final DateTime paymentDate;

  /// Periodo que cubre el pago, formato 'YYYY-MM' (ej. '2026-06').
  final String monthCovered;
  final String registeredById;

  /// `code` de una fila de `payment_methods` (catálogo editable por el
  /// Superadmin — ver [migración 069]). No es un enum: puede haber valores
  /// nuevos que la app aún no conoce; se muestra el `label` del catálogo.
  final String method;
  final String? notes;

  /// Concepto en texto libre del cobro (ej. "Renta de junio", "Depósito").
  /// Se muestra en el listado de cobros y en el recibo.
  final String? concept;

  /// PAGO ÚNICO: cobro fuera del ciclo de renta (depósito, penalización, cuota
  /// extra). NO baja el adeudo del residente ni recorre su próximo vencimiento.
  final bool isOneOff;

  final bool isCancelled;
  final String? cancellationReason;
  final String? cancelledById;

  /// null mientras el pago no se ha sincronizado con Supabase (offline-first).
  final DateTime? syncedAt;

  bool get isPendingSync => syncedAt == null;

  Payment cancel({required String reason, required String byUserId}) => Payment(
        id: id,
        committeeId: committeeId,
        memberId: memberId,
        amount: amount,
        paymentDate: paymentDate,
        monthCovered: monthCovered,
        registeredById: registeredById,
        method: method,
        notes: notes,
        concept: concept,
        isOneOff: isOneOff,
        isCancelled: true,
        cancellationReason: reason,
        cancelledById: byUserId,
        syncedAt: null,
      );

  factory Payment.fromJson(Map<String, dynamic> json) => Payment(
        id: json['payment_id'] as String,
        committeeId: json['committee_id'] as String,
        memberId: json['member_id'] as String,
        amount: (json['amount'] as num).toDouble(),
        paymentDate: DateTime.parse(json['payment_date'] as String),
        monthCovered: json['month_covered'] as String,
        registeredById: json['registered_by_id'] as String,
        method: json['payment_method'] as String? ?? 'cash',
        notes: json['notes'] as String?,
        concept: json['concept'] as String?,
        isOneOff: json['is_one_off'] as bool? ?? false,
        isCancelled: json['is_cancelled'] as bool? ?? false,
        cancellationReason: json['cancellation_reason'] as String?,
        cancelledById: json['cancelled_by_id'] as String?,
        syncedAt: json['synced_at'] is String ? DateTime.tryParse(json['synced_at'] as String) : null,
      );

  Map<String, dynamic> toJson() => {
        'payment_id': id,
        'committee_id': committeeId,
        'member_id': memberId,
        'amount': amount,
        'payment_date': paymentDate.toUtc().toIso8601String(),
        'month_covered': monthCovered,
        'registered_by_id': registeredById,
        'payment_method': method,
        'notes': notes,
        'concept': concept,
        'is_one_off': isOneOff,
        'is_cancelled': isCancelled,
        'cancellation_reason': cancellationReason,
        'cancelled_by_id': cancelledById,
        'synced_at': syncedAt?.toUtc().toIso8601String(),
      };
}
