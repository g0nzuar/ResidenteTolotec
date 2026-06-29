/// Reunión convocada por el staff (vocal/tesorero). Tabla `meetings`.
class Meeting {
  const Meeting({
    required this.id,
    required this.committeeId,
    required this.reason,
    required this.place,
    required this.scheduledAt,
    this.createdById,
    this.status = 'active',
    this.createdAt,
    this.finishedAt,
  });

  final String id;
  final String committeeId;
  final String reason;
  final String place;
  final DateTime scheduledAt;
  final String? createdById;

  /// 'active' (visible hasta finalizarla) | 'finished'.
  final String status;
  final DateTime? createdAt;
  final DateTime? finishedAt;

  bool get isActive => status == 'active';

  factory Meeting.fromJson(Map<String, dynamic> json) => Meeting(
        id: json['meeting_id'] as String,
        committeeId: json['committee_id'] as String,
        reason: (json['reason'] as String?) ?? '',
        place: (json['place'] as String?) ?? '',
        scheduledAt: DateTime.tryParse(json['scheduled_at'] as String? ?? '') ?? DateTime.now(),
        createdById: json['created_by_id'] as String?,
        status: (json['status'] as String?) ?? 'active',
        createdAt: _date(json['created_at']),
        finishedAt: _date(json['finished_at']),
      );

  Map<String, dynamic> toJson() => {
        'meeting_id': id,
        'committee_id': committeeId,
        'reason': reason,
        'place': place,
        'scheduled_at': scheduledAt.toUtc().toIso8601String(),
        'created_by_id': createdById,
        'status': status,
      };

  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
}

/// Para mostrar: todas las activas/próximas + solo las últimas 5 finalizadas,
/// de la más reciente a la más antigua.
List<Meeting> meetingsForDisplay(List<Meeting> all) {
  int byDateDesc(Meeting a, Meeting b) => b.scheduledAt.compareTo(a.scheduledAt);
  final active = all.where((m) => m.isActive).toList()..sort(byDateDesc);
  final finished = all.where((m) => !m.isActive).toList()..sort(byDateDesc);
  return [...active, ...finished.take(5)];
}
