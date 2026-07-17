/// Tipo de notificación dirigida a un usuario. El `value` coincide con el ENUM
/// `notifications.type` de Postgres (ANALISIS_ARQUITECTURA_MVP.md §3.9).
enum NotificationType {
  paymentReceived('payment_received'),
  paymentCancelled('payment_cancelled'),
  tariffChanged('tariff_changed'),
  newAnnouncement('new_announcement'),
  announcementRead('announcement_read'),
  paymentPending('payment_pending'),
  receiptAcknowledged('receipt_acknowledged'),
  anomalyReported('anomaly_reported'),
  anomalyAttended('anomaly_attended'),
  ineSubmitted('ine_submitted'),
  ineApproved('ine_approved'),
  ineRejected('ine_rejected'),
  committeePending('committee_pending'),
  committeeVerified('committee_verified'),
  joinRequested('join_requested'),
  joinApproved('join_approved'),
  joinRejected('join_rejected'),
  meetingCalled('meeting_called'),
  paymentDueSoon('payment_due_soon'),
  paymentDueToday('payment_due_today'),
  bugReported('bug_reported');

  const NotificationType(this.value);
  final String value;

  static NotificationType fromValue(String value) => NotificationType.values
      .firstWhere((t) => t.value == value, orElse: () => NotificationType.newAnnouncement);
}

/// Notificación a un usuario. Tabla `notifications`.
///
/// Alimenta el dashboard del vecino (pagos pendientes, avisos, cambios de
/// tarifa) y avisa al tesorero cuando un vecino da acuse de un recibo.
/// Se llama `AppNotification` para no chocar con el plugin de notificaciones.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    this.description,
    this.committeeId,
    this.data,
    this.isRead = false,
    this.createdAt,
    this.readAt,
  });

  final String id;
  final String userId;
  final NotificationType type;
  final String title;
  final String? description;

  /// Comité al que pertenece (avisos): permite al tesorero/vocal ver quién leyó.
  final String? committeeId;

  /// Datos extra para contexto (ej. receipt_id, committee_id). JSONB en Postgres.
  final Map<String, dynamic>? data;
  final bool isRead;
  final DateTime? createdAt;
  final DateTime? readAt;

  AppNotification markRead({DateTime? at}) => AppNotification(
        id: id,
        userId: userId,
        type: type,
        title: title,
        description: description,
        committeeId: committeeId,
        data: data,
        isRead: true,
        createdAt: createdAt,
        readAt: at ?? DateTime.now(),
      );

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
        id: json['notification_id'] as String,
        userId: json['user_id'] as String,
        type: NotificationType.fromValue(json['type'] as String? ?? 'new_announcement'),
        title: json['title'] as String,
        description: json['description'] as String?,
        committeeId: json['committee_id'] as String?,
        data: json['data'] as Map<String, dynamic>?,
        isRead: json['is_read'] as bool? ?? false,
        createdAt: _date(json['created_at']),
        readAt: _date(json['read_at']),
      );

  Map<String, dynamic> toJson() => {
        'notification_id': id,
        'user_id': userId,
        'type': type.value,
        'title': title,
        'description': description,
        'committee_id': committeeId,
        'data': data,
        'is_read': isRead,
        'created_at': createdAt?.toUtc().toIso8601String(),
        'read_at': readAt?.toUtc().toIso8601String(),
      };

  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
}

/// Acuse de lectura de un aviso: quién y si ya lo leyó (vista del tesorero/vocal).
class NotificationReceipt {
  const NotificationReceipt({required this.name, required this.isRead, this.readAt});
  final String name;
  final bool isRead;
  final DateTime? readAt;
}
