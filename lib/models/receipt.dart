/// Recibo de un pago. Tabla `receipts`.
///
/// El recibo es la pieza central que ve el vecino (y replica el comité). Según
/// el contexto del producto debe mostrar: qué admin lo emitió (datos de su
/// perfil), monto, periodo, descripción, detalles adicionales, el timestamp de
/// envío y un botón de ACUSE RECIBIDO.
///
/// Importante: monto/periodo/admin se derivan del `payment` + `committee` +
/// usuario admin al construir el PDF; aquí se guardan también `description` y
/// `details` (texto libre del tesorero) y el estado de envío/acuse.
class Receipt {
  const Receipt({
    required this.id,
    required this.paymentId,
    required this.committeeId,
    required this.memberId,
    required this.issuedByAdminId,
    this.issuedByName,
    this.issuedByRole,
    this.description,
    this.details,
    this.pdfUrl,
    this.generatedAt,
    this.sentVia,
    this.sentAt,
    this.acknowledgedAt,
    this.acknowledgedById,
  });

  final String id;
  final String paymentId;
  final String committeeId;
  final String memberId;

  /// Usuario admin (tesorero/vocal) que emitió el recibo; su perfil se muestra al vecino.
  final String issuedByAdminId;

  /// Nombre y rol del emisor, guardados al emitir, para mostrar "Expedido por:
  /// [Rol] [Nombre]" en el recibo del vecino (ej. "Vocal José Martínez").
  final String? issuedByName;
  final String? issuedByRole;

  /// Concepto corto del recibo (ej. "Cuota de agua").
  final String? description;

  /// Detalles adicionales en texto libre que captura el tesorero.
  final String? details;

  final String? pdfUrl;
  final DateTime? generatedAt;

  /// Canal de envío: 'whatsapp' | 'email' | 'downloaded'. WhatsApp es el principal.
  final String? sentVia;

  /// Timestamp en que se envió el recibo al vecino.
  final DateTime? sentAt;

  /// ACUSE RECIBIDO: timestamp en que el vecino confirmó la lectura.
  final DateTime? acknowledgedAt;
  final String? acknowledgedById;

  bool get isAcknowledged => acknowledgedAt != null;
  bool get isSent => sentAt != null;

  /// Marca el acuse recibido por parte del vecino (genera notificación al tesorero).
  /// Etiqueta "Expedido por: [Rol] [Nombre]" (cuando se guardó el emisor).
  String? get issuedByLabel {
    final n = issuedByName?.trim();
    if (n == null || n.isEmpty) return null;
    final r = issuedByRole?.trim();
    return (r == null || r.isEmpty) ? n : '$r $n';
  }

  Receipt acknowledge({required String byUserId, DateTime? at}) => Receipt(
        id: id,
        paymentId: paymentId,
        committeeId: committeeId,
        memberId: memberId,
        issuedByAdminId: issuedByAdminId,
        issuedByName: issuedByName,
        issuedByRole: issuedByRole,
        description: description,
        details: details,
        pdfUrl: pdfUrl,
        generatedAt: generatedAt,
        sentVia: sentVia,
        sentAt: sentAt,
        acknowledgedAt: at ?? DateTime.now(),
        acknowledgedById: byUserId,
      );

  factory Receipt.fromJson(Map<String, dynamic> json) => Receipt(
        id: json['receipt_id'] as String,
        paymentId: json['payment_id'] as String,
        committeeId: json['committee_id'] as String,
        memberId: json['member_id'] as String,
        issuedByAdminId: json['issued_by_admin_id'] as String,
        issuedByName: json['issued_by_name'] as String?,
        issuedByRole: json['issued_by_role'] as String?,
        description: json['description'] as String?,
        details: json['details'] as String?,
        pdfUrl: json['pdf_url'] as String?,
        generatedAt: _date(json['generated_at']),
        sentVia: json['sent_via'] as String?,
        sentAt: _date(json['sent_at']),
        acknowledgedAt: _date(json['acknowledged_at']),
        acknowledgedById: json['acknowledged_by_id'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'receipt_id': id,
        'payment_id': paymentId,
        'committee_id': committeeId,
        'member_id': memberId,
        'issued_by_admin_id': issuedByAdminId,
        'issued_by_name': issuedByName,
        'issued_by_role': issuedByRole,
        'description': description,
        'details': details,
        'pdf_url': pdfUrl,
        'generated_at': generatedAt?.toUtc().toIso8601String(),
        'sent_via': sentVia,
        'sent_at': sentAt?.toUtc().toIso8601String(),
        'acknowledged_at': acknowledgedAt?.toUtc().toIso8601String(),
        'acknowledged_by_id': acknowledgedById,
      };

  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
}
