/// Cambio de tarifa de un comité. Tabla `tariff_history`.
///
/// Audit trail: los cambios de cuota se registran (no se sobreescriben) para
/// poder explicarlos en la asamblea. Ver CLAUDE.md > Restricciones.
class TariffChange {
  const TariffChange({
    required this.id,
    required this.committeeId,
    required this.oldAmount,
    required this.newAmount,
    required this.changedById,
    this.memberId,
    this.reason,
    this.changedAt,
  });

  final String id;
  final String committeeId;

  /// Residente cuya cuota cambió. Null = cambio legado a nivel inmueble
  /// (migración 052). Con residente, la notificación va solo a ese residente.
  final String? memberId;
  final double oldAmount;
  final double newAmount;
  final String changedById;
  final String? reason;
  final DateTime? changedAt;

  factory TariffChange.fromJson(Map<String, dynamic> json) => TariffChange(
        id: json['tariff_history_id'] as String,
        committeeId: json['committee_id'] as String,
        memberId: json['member_id'] as String?,
        oldAmount: (json['old_amount'] as num?)?.toDouble() ?? 0,
        newAmount: (json['new_amount'] as num).toDouble(),
        changedById: json['changed_by_id'] as String,
        reason: json['reason'] as String?,
        // La columna en Postgres es `created_at` (la tabla `tariff_history`
        // no tiene `changed_at`); el campo Dart se llama `changedAt`.
        changedAt: json['created_at'] is String ? DateTime.tryParse(json['created_at'] as String) : null,
      );

  Map<String, dynamic> toJson() => {
        'tariff_history_id': id,
        'committee_id': committeeId,
        'member_id': memberId,
        'old_amount': oldAmount,
        'new_amount': newAmount,
        'changed_by_id': changedById,
        'reason': reason,
        'created_at': changedAt?.toUtc().toIso8601String(),
      };
}
