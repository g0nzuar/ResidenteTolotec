/// Tipo de desperfecto sugerido (catálogo editable por el Superadmin). Solo
/// alimenta las sugerencias del formulario de reporte; el residente siempre
/// puede escribir un motivo libre. A diferencia de [CatalogEntry], sí se
/// puede borrar de verdad: no hay columna que dependa de este `id`.
class FailureType {
  const FailureType({
    required this.id,
    required this.name,
    this.sortOrder = 0,
    this.isActive = true,
  });

  final String id;
  final String name;
  final int sortOrder;
  final bool isActive;

  factory FailureType.fromJson(Map<String, dynamic> json) => FailureType(
        id: json['id'] as String,
        name: json['name'] as String,
        sortOrder: json['sort_order'] as int? ?? 0,
        isActive: json['is_active'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sort_order': sortOrder,
        'is_active': isActive,
      };
}
