import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/committee.dart';
import '../../../models/expense.dart';
import '../../../models/member.dart';
import '../../../models/payment.dart';
import '../../../providers/data_providers.dart';

/// Periodos que puede elegir el administrador para armar su reporte.
/// [custom] usa el rango que el usuario elija con el selector de fechas.
enum ReportPeriod {
  thisMonth('Este mes'),
  last3Months('Últimos 3 meses'),
  thisYear('Este año'),
  all('Todo el historial'),
  custom('Periodo personalizado');

  const ReportPeriod(this.label);
  final String label;

  /// Fecha desde la que cuenta el periodo (null = sin límite). [custom] no
  /// tiene fecha propia: la resuelve [ReportBuilderState.rangeFrom].
  DateTime? get from {
    final now = DateTime.now();
    return switch (this) {
      ReportPeriod.thisMonth => DateTime(now.year, now.month, 1),
      ReportPeriod.last3Months => DateTime(now.year, now.month - 2, 1),
      ReportPeriod.thisYear => DateTime(now.year, 1, 1),
      ReportPeriod.all => null,
      ReportPeriod.custom => null,
    };
  }
}

/// Estado del armador de reportes: todos los filtros que el administrador
/// puede combinar. Sin presets guardados (decisión de producto): se arma y se
/// exporta cada vez.
class ReportBuilderState {
  const ReportBuilderState({
    this.committeeIds = const {},
    this.period = ReportPeriod.thisMonth,
    this.customRange,
    this.includeIngresos = true,
    this.includeGastos = true,
    this.oneOffFilter,
    this.method,
    this.memberId,
    this.delinquentFilter,
    this.expenseCategory,
    this.roomName,
  });

  /// Inmuebles a incluir; vacío = todos los del administrador.
  final Set<String> committeeIds;

  final ReportPeriod period;

  /// Solo se usa cuando [period] es [ReportPeriod.custom].
  final DateTimeRange? customRange;

  final bool includeIngresos;
  final bool includeGastos;

  /// null = todos los cobros; true = solo pago único; false = solo cobros normales.
  final bool? oneOffFilter;

  /// null = todas las formas de pago. `code` de `payment_methods`.
  final String? method;

  /// null = todos los residentes.
  final String? memberId;

  /// null = todos los residentes; true = solo deudores; false = solo al corriente.
  final bool? delinquentFilter;

  /// null = todas las categorías de gasto. `code` de `expense_categories`.
  final String? expenseCategory;

  /// null = todas las habitaciones.
  final String? roomName;

  /// Fecha desde la que cuenta el reporte, resolviendo el periodo elegido
  /// (incluido el rango personalizado).
  DateTime? get rangeFrom => period == ReportPeriod.custom ? customRange?.start : period.from;

  /// Fecha hasta la que cuenta el reporte (null = sin límite / hoy).
  DateTime? get rangeTo => period == ReportPeriod.custom ? customRange?.end : null;

  /// `true` si hay algún filtro activo más allá de periodo + incluir ambos
  /// tipos de movimiento (para mostrar un indicador visual en "Filtros avanzados").
  bool get hasAdvancedFilters =>
      oneOffFilter != null ||
      method != null ||
      memberId != null ||
      delinquentFilter != null ||
      expenseCategory != null ||
      roomName != null;

  ReportBuilderState copyWith({
    Set<String>? committeeIds,
    ReportPeriod? period,
    Object? customRange = _sentinel,
    bool? includeIngresos,
    bool? includeGastos,
    Object? oneOffFilter = _sentinel,
    Object? method = _sentinel,
    Object? memberId = _sentinel,
    Object? delinquentFilter = _sentinel,
    Object? expenseCategory = _sentinel,
    Object? roomName = _sentinel,
  }) =>
      ReportBuilderState(
        committeeIds: committeeIds ?? this.committeeIds,
        period: period ?? this.period,
        customRange: customRange == _sentinel ? this.customRange : customRange as DateTimeRange?,
        includeIngresos: includeIngresos ?? this.includeIngresos,
        includeGastos: includeGastos ?? this.includeGastos,
        oneOffFilter: oneOffFilter == _sentinel ? this.oneOffFilter : oneOffFilter as bool?,
        method: method == _sentinel ? this.method : method as String?,
        memberId: memberId == _sentinel ? this.memberId : memberId as String?,
        delinquentFilter: delinquentFilter == _sentinel ? this.delinquentFilter : delinquentFilter as bool?,
        expenseCategory: expenseCategory == _sentinel ? this.expenseCategory : expenseCategory as String?,
        roomName: roomName == _sentinel ? this.roomName : roomName as String?,
      );

  static const _sentinel = Object();
}

class ReportBuilderViewModel extends AutoDisposeNotifier<ReportBuilderState> {
  @override
  ReportBuilderState build() => const ReportBuilderState();

  void setCommittees(Set<String> ids) => state = state.copyWith(committeeIds: ids);
  void setPeriod(ReportPeriod period) => state = state.copyWith(period: period);
  void setCustomRange(DateTimeRange range) =>
      state = state.copyWith(period: ReportPeriod.custom, customRange: range);
  void setIncludeIngresos(bool v) => state = state.copyWith(includeIngresos: v);
  void setIncludeGastos(bool v) => state = state.copyWith(includeGastos: v);
  void setOneOffFilter(bool? v) => state = state.copyWith(oneOffFilter: v);
  void setMethod(String? v) => state = state.copyWith(method: v);
  void setMemberId(String? v) => state = state.copyWith(memberId: v);
  void setDelinquentFilter(bool? v) => state = state.copyWith(delinquentFilter: v);
  void setExpenseCategory(String? v) => state = state.copyWith(expenseCategory: v);
  void setRoomName(String? v) => state = state.copyWith(roomName: v);

  void reset() => state = const ReportBuilderState();
}

final reportBuilderViewModelProvider =
    AutoDisposeNotifierProvider<ReportBuilderViewModel, ReportBuilderState>(
  ReportBuilderViewModel.new,
);

/// Un pago con su inmueble y (si se encontró) el residente al que pertenece.
typedef ReportPaymentRow = (Payment payment, Committee committee, Member? member);

/// Un gasto con su inmueble.
typedef ReportExpenseRow = (Expense expense, Committee committee);

/// Un residente con su inmueble.
typedef ReportMemberRow = (Member member, Committee committee);

/// Resultado ya filtrado, listo para mostrar en pantalla y exportar.
class ReportResult {
  const ReportResult({
    required this.payments,
    required this.expenses,
    required this.members,
    required this.totalMembers,
    required this.debtorsCount,
  });

  final List<ReportPaymentRow> payments;
  final List<ReportExpenseRow> expenses;

  /// Residentes dentro del alcance de inmueble/habitación/residente, ya con el
  /// filtro de estado (deudor/al corriente) aplicado.
  final List<ReportMemberRow> members;

  /// Total de residentes considerados por los filtros de inmueble/habitación/
  /// residente, SIN aplicar el filtro de estado (denominador de "N de M").
  final int totalMembers;

  /// Cuántos de [totalMembers] tienen adeudo, sin importar el filtro de
  /// estado (para que el resumen "N de M con adeudo" siempre sea correcto).
  final int debtorsCount;

  double get ingresos => payments.fold<double>(0, (s, r) => s + r.$1.amount);
  double get gastos => expenses.fold<double>(0, (s, r) => s + r.$1.amount);
  double get saldo => ingresos - gastos;
}

/// Computa el reporte filtrado a partir del estado del armador y los datos
/// crudos multi-inmueble ([allMyPaymentsProvider], [allMyExpensesProvider],
/// [allMyMembersProvider]). Todo el filtrado ocurre en memoria: los repos solo
/// filtran pagos por `monthCovered`, no por rango de fechas ni tipo.
final reportResultProvider = Provider.autoDispose<ReportResult>((ref) {
  final filters = ref.watch(reportBuilderViewModelProvider);
  final allPayments = ref.watch(allMyPaymentsProvider).valueOrNull ?? const <(Payment, Committee)>[];
  final allExpenses = ref.watch(allMyExpensesProvider).valueOrNull ?? const <(Expense, Committee)>[];
  final allMembers =
      ref.watch(allMyMembersProvider).valueOrNull ?? const <(Member, Committee, String?)>[];

  final roomByMember = {for (final (m, _, room) in allMembers) m.id: room};
  final memberById = {for (final (m, _, _) in allMembers) m.id: m};

  bool committeeMatches(String committeeId) =>
      filters.committeeIds.isEmpty || filters.committeeIds.contains(committeeId);
  bool afterFrom(DateTime d) => filters.rangeFrom == null || !d.toLocal().isBefore(filters.rangeFrom!);
  bool beforeTo(DateTime d) => filters.rangeTo == null || !d.toLocal().isAfter(filters.rangeTo!);

  final payments = !filters.includeIngresos
      ? const <ReportPaymentRow>[]
      : [
          for (final (p, c) in allPayments)
            if (committeeMatches(c.id) &&
                afterFrom(p.paymentDate) &&
                beforeTo(p.paymentDate) &&
                (filters.oneOffFilter == null || p.isOneOff == filters.oneOffFilter) &&
                (filters.method == null || p.method == filters.method) &&
                (filters.memberId == null || p.memberId == filters.memberId) &&
                (filters.roomName == null || roomByMember[p.memberId] == filters.roomName))
              (p, c, memberById[p.memberId]),
        ];

  final expenses = !filters.includeGastos
      ? const <ReportExpenseRow>[]
      : [
          for (final (e, c) in allExpenses)
            if (committeeMatches(c.id) &&
                afterFrom(e.expenseDate) &&
                beforeTo(e.expenseDate) &&
                (filters.expenseCategory == null || e.category == filters.expenseCategory))
              (e, c),
        ];

  // Residentes dentro del alcance de inmueble/habitación/residente elegido,
  // sin aplicar todavía el filtro de estado (para poder contar "N de M").
  final scopedMembers = [
    for (final (m, c, room) in allMembers)
      if (committeeMatches(c.id) &&
          (filters.roomName == null || room == filters.roomName) &&
          (filters.memberId == null || m.id == filters.memberId))
        (m, c),
  ];
  final filteredMembers = [
    for (final (m, c) in scopedMembers)
      if (filters.delinquentFilter == null || m.isDelinquent == filters.delinquentFilter) (m, c),
  ];

  return ReportResult(
    payments: payments,
    expenses: expenses,
    members: filteredMembers,
    totalMembers: scopedMembers.length,
    debtorsCount: scopedMembers.where((r) => r.$1.isDelinquent).length,
  );
});
