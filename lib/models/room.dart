/// Habitación / unidad de un inmueble (rentas). Tabla `rooms`. El administrador
/// define el catálogo por inmueble y asigna una habitación a cada residente
/// (`committee_members.room_id`).
class Room {
  const Room({
    required this.id,
    required this.committeeId,
    required this.name,
    this.createdAt,
  });

  final String id;
  final String committeeId;
  final String name;
  final DateTime? createdAt;

  factory Room.fromJson(Map<String, dynamic> json) => Room(
        id: json['room_id'] as String,
        committeeId: json['committee_id'] as String,
        name: json['name'] as String,
        createdAt: json['created_at'] is String
            ? DateTime.tryParse(json['created_at'] as String)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'room_id': id,
        'committee_id': committeeId,
        'name': name,
        'created_at': createdAt?.toUtc().toIso8601String(),
      };
}
