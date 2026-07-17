/// Gasto del comité (cloro, electricidad, fontanero…). Tabla `expenses`.
/// Alimenta el reporte de asamblea junto con los ingresos.
class Expense {
  const Expense({
    required this.id,
    required this.committeeId,
    this.category = 'other',
    required this.description,
    required this.amount,
    required this.expenseDate,
    required this.registeredById,
    this.createdAt,
  });

  final String id;
  final String committeeId;

  /// `code` de una fila de `expense_categories` (catálogo editable por el
  /// Superadmin — ver migración 069). No es un enum.
  final String category;
  final String description;
  final double amount;
  final DateTime expenseDate;
  final String registeredById;
  final DateTime? createdAt;

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
        id: json['expense_id'] as String,
        committeeId: json['committee_id'] as String,
        category: json['category'] as String? ?? 'other',
        description: json['description'] as String,
        amount: (json['amount'] as num).toDouble(),
        expenseDate: DateTime.parse(json['expense_date'] as String),
        registeredById: json['registered_by_id'] as String,
        createdAt: json['created_at'] is String ? DateTime.tryParse(json['created_at'] as String) : null,
      );

  Map<String, dynamic> toJson() => {
        'expense_id': id,
        'committee_id': committeeId,
        'category': category,
        'description': description,
        'amount': amount,
        'expense_date': expenseDate.toUtc().toIso8601String(),
        'registered_by_id': registeredById,
        'created_at': createdAt?.toUtc().toIso8601String(),
      };
}
