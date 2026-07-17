/// Reporte de anomalía que hace un vecino (fuga, sin agua, etc.). Tabla
/// `anomaly_reports`. Llega como notificación al tesorero/vocal, que lo atienden
/// y contactan al vecino por WhatsApp.
class AnomalyReport {
  const AnomalyReport({
    required this.id,
    required this.committeeId,
    required this.reporterName,
    required this.failureType,
    required this.address,
    this.memberId,
    this.reporterPhone,
    this.details,
    this.status = 'pending',
    this.attendedById,
    this.attendedAt,
    this.createdById,
    this.createdAt,
  });

  final String id;
  final String committeeId;
  final String? memberId;
  final String reporterName;

  /// Celular con WhatsApp para contactar a quien reporta.
  final String? reporterPhone;
  final String failureType;
  final String address;
  final String? details;

  /// 'pending' | 'attended'.
  final String status;
  final String? attendedById;
  final DateTime? attendedAt;
  final String? createdById;
  final DateTime? createdAt;

  bool get isAttended => status == 'attended';

  factory AnomalyReport.fromJson(Map<String, dynamic> json) => AnomalyReport(
        id: json['anomaly_id'] as String,
        committeeId: json['committee_id'] as String,
        memberId: json['member_id'] as String?,
        reporterName: json['reporter_name'] as String? ?? 'Residente',
        reporterPhone: json['reporter_phone'] as String?,
        failureType: json['failure_type'] as String? ?? 'Otro',
        address: json['address'] as String? ?? '',
        details: json['details'] as String?,
        status: json['status'] as String? ?? 'pending',
        attendedById: json['attended_by_id'] as String?,
        attendedAt: _date(json['attended_at']),
        createdById: json['created_by_id'] as String?,
        createdAt: _date(json['created_at']),
      );

  Map<String, dynamic> toJson() => {
        'anomaly_id': id,
        'committee_id': committeeId,
        'member_id': memberId,
        'reporter_name': reporterName,
        'reporter_phone': reporterPhone,
        'failure_type': failureType,
        'address': address,
        'details': details,
        'status': status,
        'attended_by_id': attendedById,
        'attended_at': attendedAt?.toUtc().toIso8601String(),
        'created_by_id': createdById,
        'created_at': createdAt?.toUtc().toIso8601String(),
      };

  AnomalyReport attend({required String byUserId, DateTime? at}) => AnomalyReport(
        id: id,
        committeeId: committeeId,
        memberId: memberId,
        reporterName: reporterName,
        reporterPhone: reporterPhone,
        failureType: failureType,
        address: address,
        details: details,
        status: 'attended',
        attendedById: byUserId,
        attendedAt: at ?? DateTime.now(),
        createdById: createdById,
        createdAt: createdAt,
      );

  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
}
