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

  /// Vigencia efectiva: si el aviso no trae fecha, se asume 8 días desde su
  /// publicación (regla de producto para clasificar vigentes vs vencidos).
  DateTime get effectiveExpiry =>
      expiresAt ?? (createdAt ?? DateTime.now()).add(const Duration(days: 8));

  bool get isCurrentlyValid => isActive && effectiveExpiry.isAfter(DateTime.now());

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
        'created_at': createdAt?.toUtc().toIso8601String(),
        'is_active': isActive,
        'expires_at': expiresAt?.toUtc().toIso8601String(),
        'is_important': isImportant,
      };

  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
}

/// Para mostrar: todos los avisos vigentes (importantes fijados arriba) + solo
/// los últimos 5 vencidos, de la más reciente a la más antigua. Vigencia 8 días
/// por defecto para los que no traen fecha.
List<Announcement> announcementsForDisplay(List<Announcement> all) {
  int byDateDesc(Announcement a, Announcement b) =>
      (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0));
  final valid = all.where((a) => a.isCurrentlyValid).toList()
    ..sort((a, b) {
      if (a.isImportant != b.isImportant) return a.isImportant ? -1 : 1;
      return byDateDesc(a, b);
    });
  final expired = all.where((a) => !a.isCurrentlyValid).toList()..sort(byDateDesc);
  return [...valid, ...expired.take(5)];
}
