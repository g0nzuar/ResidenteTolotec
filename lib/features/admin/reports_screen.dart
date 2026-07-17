import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/committee_vocab.dart';
import '../../core/format.dart';
import '../../core/pdf/pdf_service.dart';
import '../../core/share_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/catalog_entry.dart';
import '../../models/enums.dart';
import '../../providers/data_providers.dart';
import '../../providers/session_providers.dart';
import 'view_models/report_builder_view_model.dart';

/// Armador de reportes del administrador: combina filtros (inmueble, periodo,
/// tipo de cobro, forma de pago, residente, estado de cuenta, categoría de
/// gasto, habitación) sobre TODOS sus inmuebles y exporta el resultado en PDF
/// o imagen. Ver CLAUDE.md > Reportes.
class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final filters = ref.watch(reportBuilderViewModelProvider);
    final vm = ref.read(reportBuilderViewModelProvider.notifier);
    final result = ref.watch(reportResultProvider);
    final committees = ref.watch(myCommitteesProvider).valueOrNull ?? const [];
    final allMembers = ref.watch(allMyMembersProvider).valueOrNull ?? const [];
    final activeCommittee = ref.watch(activeCommitteeProvider).valueOrNull;
    final paymentMethods = (ref.watch(paymentMethodsProvider).valueOrNull ?? const <CatalogEntry>[])
        .where((m) => m.isActive)
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final expenseCategories = (ref.watch(expenseCategoriesProvider).valueOrNull ?? const <CatalogEntry>[])
        .where((c) => c.isActive)
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final methodLabels = {for (final m in paymentMethods) m.code: m.label};
    final categoryLabels = {for (final c in expenseCategories) c.code: c.label};

    // Vocabulario: el del único inmueble filtrado, o el del inmueble activo
    // como valor por defecto cuando el reporte abarca varios.
    final singleCommittee =
        filters.committeeIds.length == 1 ? committees.where((c) => c.id == filters.committeeIds.first).firstOrNull : null;
    final vocab = CommitteeVocab.forKind(
      singleCommittee?.propertyKind ?? activeCommittee?.propertyKind ?? PropertyKind.rental,
    );

    // Residentes y habitaciones disponibles según el inmueble filtrado (solo
    // para poblar los dropdowns; no aplica el resto de filtros).
    final scopedMembers = allMembers
        .where((e) => filters.committeeIds.isEmpty || filters.committeeIds.contains(e.$2.id))
        .toList()
      ..sort((a, b) => a.$1.name.compareTo(b.$1.name));
    final roomNames = {for (final e in scopedMembers) if (e.$3 != null) e.$3!}.toList()..sort();

    final multiCommittee = filters.committeeIds.isEmpty ? committees.length > 1 : filters.committeeIds.length > 1;
    final scopeLabel = filters.committeeIds.isEmpty
        ? (committees.length > 1 ? 'Todos tus inmuebles' : (committees.firstOrNull?.name ?? 'Tu inmueble'))
        : filters.committeeIds.length == 1
            ? (singleCommittee?.name ?? 'Inmueble')
            : '${filters.committeeIds.length} inmuebles seleccionados';
    final periodLabel = filters.period == ReportPeriod.custom && filters.customRange != null
        ? '${formatDate(filters.customRange!.start)} – ${formatDate(filters.customRange!.end)}'
        : filters.period.label;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Arma tu reporte', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text('Combina filtros y expórtalo cuando quede como quieres.',
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 16),

        // Inmueble(s) a incluir.
        if (committees.length > 1) ...[
          Text('Inmuebles', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Todos'),
                selected: filters.committeeIds.isEmpty,
                onSelected: (_) => vm.setCommittees(const {}),
              ),
              for (final c in committees)
                ChoiceChip(
                  avatar: Icon(Icons.apartment,
                      size: 18, color: filters.committeeIds.contains(c.id) ? Colors.white : AppTheme.primary),
                  label: Text(c.name),
                  selected: filters.committeeIds.contains(c.id),
                  onSelected: (sel) {
                    final next = Set<String>.from(filters.committeeIds);
                    sel ? next.add(c.id) : next.remove(c.id);
                    vm.setCommittees(next);
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],

        // Periodo.
        Text('Periodo', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        DropdownButtonFormField<ReportPeriod>(
          initialValue: filters.period,
          isExpanded: true,
          decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
          items: [for (final p in ReportPeriod.values) DropdownMenuItem(value: p, child: Text(p.label))],
          onChanged: (v) async {
            if (v == null) return;
            if (v == ReportPeriod.custom) {
              final now = DateTime.now();
              final range = await showDateRangePicker(
                context: context,
                firstDate: DateTime(now.year - 5),
                lastDate: now,
                initialDateRange: filters.customRange,
                helpText: 'Elige el periodo',
              );
              if (range != null) vm.setCustomRange(range);
            } else {
              vm.setPeriod(v);
            }
          },
        ),
        const SizedBox(height: 12),

        // Qué incluir.
        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              label: Text('${vocab.fee} cobrada'),
              selected: filters.includeIngresos,
              onSelected: vm.setIncludeIngresos,
            ),
            FilterChip(
              label: const Text('Gastos'),
              selected: filters.includeGastos,
              onSelected: vm.setIncludeGastos,
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Filtros avanzados (colapsables, para no saturar el caso simple).
        Card(
          child: ExpansionTile(
            title: Text(filters.hasAdvancedFilters ? 'Filtros avanzados (activos)' : 'Filtros avanzados'),
            leading: const Icon(Icons.tune),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tipo de cobro', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      ChoiceChip(
                          label: const Text('Todos'),
                          selected: filters.oneOffFilter == null,
                          onSelected: (_) => vm.setOneOffFilter(null)),
                      ChoiceChip(
                          label: const Text('Cobro normal'),
                          selected: filters.oneOffFilter == false,
                          onSelected: (_) => vm.setOneOffFilter(false)),
                      ChoiceChip(
                          label: const Text('Pago único'),
                          selected: filters.oneOffFilter == true,
                          onSelected: (_) => vm.setOneOffFilter(true)),
                    ]),
                    const SizedBox(height: 16),
                    Text('Forma de pago', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      ChoiceChip(
                          label: const Text('Todas'),
                          selected: filters.method == null,
                          onSelected: (_) => vm.setMethod(null)),
                      for (final m in paymentMethods)
                        ChoiceChip(
                            label: Text(m.label),
                            selected: filters.method == m.code,
                            onSelected: (_) => vm.setMethod(m.code)),
                    ]),
                    const SizedBox(height: 16),
                    Text('Estado del residente', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      ChoiceChip(
                          label: const Text('Todos'),
                          selected: filters.delinquentFilter == null,
                          onSelected: (_) => vm.setDelinquentFilter(null)),
                      ChoiceChip(
                          label: const Text('Deudores'),
                          selected: filters.delinquentFilter == true,
                          onSelected: (_) => vm.setDelinquentFilter(true)),
                      ChoiceChip(
                          label: const Text('Al corriente'),
                          selected: filters.delinquentFilter == false,
                          onSelected: (_) => vm.setDelinquentFilter(false)),
                    ]),
                    const SizedBox(height: 16),
                    Text('Categoría de gasto', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String?>(
                      initialValue: filters.expenseCategory,
                      isExpanded: true,
                      decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Todas')),
                        for (final c in expenseCategories) DropdownMenuItem(value: c.code, child: Text(c.label)),
                      ],
                      onChanged: vm.setExpenseCategory,
                    ),
                    const SizedBox(height: 16),
                    Text('Residente', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String?>(
                      initialValue: filters.memberId,
                      isExpanded: true,
                      decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Todos')),
                        for (final e in scopedMembers) DropdownMenuItem(value: e.$1.id, child: Text(e.$1.name)),
                      ],
                      onChanged: vm.setMemberId,
                    ),
                    if (roomNames.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text('Habitación', style: theme.textTheme.labelLarge),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String?>(
                        initialValue: filters.roomName,
                        isExpanded: true,
                        decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('Todas')),
                          for (final r in roomNames) DropdownMenuItem(value: r, child: Text(r)),
                        ],
                        onChanged: vm.setRoomName,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: vm.reset,
                        icon: const Icon(Icons.restart_alt),
                        label: const Text('Quitar todos los filtros'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Vista previa del resultado.
        Card(
          color: AppTheme.primary,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Saldo', style: TextStyle(color: Colors.white70, fontSize: 16)),
                const SizedBox(height: 4),
                Text('\$${result.saldo.toStringAsFixed(0)}',
                    style: theme.textTheme.displaySmall?.copyWith(color: Colors.white)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (filters.includeIngresos)
          _Row(label: '${vocab.fee} cobrada', value: '\$${result.ingresos.toStringAsFixed(0)}', color: Colors.green.shade700),
        if (filters.includeGastos)
          _Row(label: 'Gastos', value: '- \$${result.gastos.toStringAsFixed(0)}', color: Colors.red.shade700),
        _Row(label: 'Residentes con adeudo', value: '${result.debtorsCount} de ${result.totalMembers}'),
        const SizedBox(height: 20),

        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _exportPdf(
                    context, vocab, scopeLabel, periodLabel, multiCommittee, result, methodLabels, categoryLabels),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Exportar PDF'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _exportImage(
                    context, vocab, scopeLabel, periodLabel, multiCommittee, result, methodLabels, categoryLabels),
                icon: const Icon(Icons.image_outlined),
                label: const Text('Exportar imagen'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'La imagen muestra solo la primera página; para reportes largos usa el PDF.',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Future<Uint8List> _buildPdfBytes(
          CommitteeVocab vocab,
          String scopeLabel,
          String periodLabel,
          bool multiCommittee,
          ReportResult result,
          Map<String, String> methodLabels,
          Map<String, String> categoryLabels) =>
      PdfService.buildCustomReport(
        scopeLabel: scopeLabel,
        periodLabel: periodLabel,
        vocab: vocab,
        multiCommittee: multiCommittee,
        totalMembers: result.totalMembers,
        debtorsCount: result.debtorsCount,
        totalPayments: result.ingresos,
        payments: [
          for (final (p, c, m) in result.payments)
            (
              date: p.paymentDate,
              resident: m?.name ?? 'Residente',
              property: c.name,
              concept: p.concept ?? (p.isOneOff ? 'Pago único' : CommitteeVocab.forKind(c.propertyKind).fee),
              method: methodLabels[p.method] ?? p.method,
              oneOff: p.isOneOff,
            ),
        ],
        expenses: [
          for (final (e, c) in result.expenses)
            (
              date: e.expenseDate,
              property: c.name,
              category: categoryLabels[e.category] ?? e.category,
              description: e.description,
              amount: e.amount,
            ),
        ],
        debtors: [
          for (final (m, c) in result.members)
            if (m.isDelinquent) (resident: m.name, property: c.name, debtLabel: m.debtLabel),
        ],
      );

  Future<void> _exportPdf(
      BuildContext context,
      CommitteeVocab vocab,
      String scopeLabel,
      String periodLabel,
      bool multiCommittee,
      ReportResult result,
      Map<String, String> methodLabels,
      Map<String, String> categoryLabels) async {
    final bytes =
        await _buildPdfBytes(vocab, scopeLabel, periodLabel, multiCommittee, result, methodLabels, categoryLabels);
    await PdfService.share(bytes, filename: 'reporte.pdf');
  }

  Future<void> _exportImage(
      BuildContext context,
      CommitteeVocab vocab,
      String scopeLabel,
      String periodLabel,
      bool multiCommittee,
      ReportResult result,
      Map<String, String> methodLabels,
      Map<String, String> categoryLabels) async {
    final bytes =
        await _buildPdfBytes(vocab, scopeLabel, periodLabel, multiCommittee, result, methodLabels, categoryLabels);
    await ShareService.sharePdfAsImage(bytes, filename: 'reporte.png');
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(label),
        trailing: Text(value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: color)),
      ),
    );
  }
}
