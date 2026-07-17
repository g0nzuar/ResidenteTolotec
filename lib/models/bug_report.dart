/// Reporte de error de la app que manda cualquier usuario (admin, auxiliar,
/// residente, superadmin) hacia el Superadmin. Tabla `bug_reports`. Sin acuse
/// de vuelta al usuario que reportó (decisión de producto).
class BugReport {
  const BugReport({
    required this.id,
    required this.reporterId,
    required this.description,
    this.committeeId,
    this.screenshotPath,
    this.status = 'pending',
    this.attendedById,
    this.attendedAt,
    this.createdAt,
  });

  final String id;
  final String reporterId;

  /// Inmueble activo del reportante al momento de reportar, si tenía uno
  /// (opcional: el superadmin y usuarios sin inmueble también pueden reportar).
  final String? committeeId;
  final String description;

  /// Ruta en el bucket privado `bug_reports` (carpeta = reporterId), o null.
  final String? screenshotPath;

  /// 'pending' | 'attended'.
  final String status;
  final String? attendedById;
  final DateTime? attendedAt;
  final DateTime? createdAt;

  bool get isAttended => status == 'attended';

  factory BugReport.fromJson(Map<String, dynamic> json) => BugReport(
        id: json['bug_report_id'] as String,
        reporterId: json['reporter_id'] as String,
        committeeId: json['committee_id'] as String?,
        description: json['description'] as String? ?? '',
        screenshotPath: json['screenshot_path'] as String?,
        status: json['status'] as String? ?? 'pending',
        attendedById: json['attended_by_id'] as String?,
        attendedAt: _date(json['attended_at']),
        createdAt: _date(json['created_at']),
      );

  Map<String, dynamic> toJson() => {
        'bug_report_id': id,
        'reporter_id': reporterId,
        'committee_id': committeeId,
        'description': description,
        'screenshot_path': screenshotPath,
        'status': status,
        'attended_by_id': attendedById,
        'attended_at': attendedAt?.toUtc().toIso8601String(),
        'created_at': createdAt?.toUtc().toIso8601String(),
      };

  BugReport attend({required String byUserId, DateTime? at}) => BugReport(
        id: id,
        reporterId: reporterId,
        committeeId: committeeId,
        description: description,
        screenshotPath: screenshotPath,
        status: 'attended',
        attendedById: byUserId,
        attendedAt: at ?? DateTime.now(),
        createdAt: createdAt,
      );

  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
}
