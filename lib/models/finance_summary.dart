import 'expense.dart';

/// Resumen financiero de un inmueble para el residente (transparencia
/// opcional, `committees.share_finances`). Solo agregados: nunca expone pagos
/// individuales de otros residentes (dato personal). Los gastos sí se listan
/// (categoría/monto/fecha/descripción no son datos personales de nadie).
class FinanceSummary {
  const FinanceSummary({
    required this.recaudado,
    required this.expenses,
    this.desde,
    this.hasta,
  });

  final double recaudado;
  final List<Expense> expenses;
  final DateTime? desde;
  final DateTime? hasta;

  double get gastado => expenses.fold<double>(0, (s, e) => s + e.amount);
  double get saldo => recaudado - gastado;
}
