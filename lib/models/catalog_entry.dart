/// Entrada de un catálogo editable por el Superadmin (formas de pago,
/// categorías de gasto). `code` es la llave estable (coincide con lo que
/// guardan `payments.payment_method`/`expenses.category`); nunca se borra de
/// verdad, solo se desactiva (`isActive=false`) para no romper el historial.
class CatalogEntry {
  const CatalogEntry({
    required this.code,
    required this.label,
    this.icon,
    this.sortOrder = 0,
    this.isActive = true,
  });

  final String code;
  final String label;

  /// Nombre de ícono Material (ej. 'science_outlined'), solo lo usan las
  /// categorías de gasto. Null para formas de pago.
  final String? icon;
  final int sortOrder;
  final bool isActive;

  CatalogEntry copyWith({String? label, String? icon, int? sortOrder, bool? isActive}) => CatalogEntry(
        code: code,
        label: label ?? this.label,
        icon: icon ?? this.icon,
        sortOrder: sortOrder ?? this.sortOrder,
        isActive: isActive ?? this.isActive,
      );

  factory CatalogEntry.fromJson(Map<String, dynamic> json) => CatalogEntry(
        code: json['code'] as String,
        label: json['label'] as String,
        icon: json['icon'] as String?,
        sortOrder: json['sort_order'] as int? ?? 0,
        isActive: json['is_active'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
        'code': code,
        'label': label,
        'icon': icon,
        'sort_order': sortOrder,
        'is_active': isActive,
      };
}
