import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ids.dart';
import '../../../models/enums.dart';
import '../../../models/expense.dart';
import '../../../providers/data_providers.dart';
import '../../../providers/repository_providers.dart';
import '../../../providers/session_providers.dart';

/// Caso de uso "registrar gasto". El formulario (bottom sheet) es efímero y vive
/// en la View; aquí queda la validación + persistencia, testeable sin widget.
final addExpenseProvider = Provider<AddExpense>(AddExpense.new);

class AddExpense {
  AddExpense(this.ref);
  final Ref ref;

  /// Devuelve `true` si se guardó; `false` si los datos no son válidos.
  Future<bool> call({
    required ExpenseCategory category,
    required String description,
    required String rawAmount,
  }) async {
    final amount = double.tryParse(rawAmount.trim());
    final desc = description.trim();
    if (amount == null || amount <= 0 || desc.isEmpty) return false;

    final user = ref.read(sessionProvider)!;
    final committeeId = ref.read(activeCommitteeIdProvider)!;
    await ref.read(expenseRepositoryProvider).add(Expense(
          id: newId(),
          committeeId: committeeId,
          category: category,
          description: desc,
          amount: amount,
          expenseDate: DateTime.now(),
          registeredById: user.id,
        ));
    ref.invalidate(expensesProvider);
    return true;
  }
}
