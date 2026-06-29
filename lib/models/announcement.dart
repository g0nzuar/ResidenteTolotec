/// Aviso comunitario. Tabla `announcements`.
///
/// Lo crea el tesorero o el vocal y aparece en el dashboard de los vecinos.
/// Ver flujo de avisos en ANALISIS_ARQUITECTURA_MVP.md §2.1.
class Announcement {
  const Announcement({
    required this.id,
    required this.committeeId,
    required this.title,
    required this.content,
    required this.createdById,
    this.createdAt,
    this.isActive = true,
    this.expiresAt,
    this.isImportant = false,
  });

  final String id;
  final String committeeId;
  final String title;
  final String content;

  /// Usuario (tesorero o vocal) que creó el aviso.
  final String createdById;
  final DateTime? createdAt;
  final bool isActive;
  final DateTime? expiresAt;

  /// Aviso importante: se fija arriba en el inicio del vecino, no se puede
  /// quitar hasta su vigencia, y el push puede ir como persistente (sticky).
  final bool isImportant;

  bool get isVisible =>
      isActive && (expiresAt == null || expiresAt!.isAfter(DateTime.now()));

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
        id: json['announcement_id'] as String,
        committeeId: json['committee_id'] as String,
        title: json['title'] as String,
        content: json['content'] as String,
        createdById: json['created_by_id'] as String,
        createdAt: _date(json['created_at']),
        isActive: json['is_active'] as bool? ?? true,
        expiresAt: _date(json['expires_at']),
        isImportant: json['is_important'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'announcement_id': id,
        'committee_id': committeeId,
        'title': title,
        'content': content,
        'created_by_id': createdById,
        'created_at': createdAt?.toIso8601String(),
        'is_active': isActive,
        'expires_at': expiresAt?.toIso8601String(),
        'is_important': isImportant,
      };

  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
}
