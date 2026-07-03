import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/committee.dart';
import '../../../models/enums.dart';
import '../../../providers/data_providers.dart';
import '../../../providers/repository_providers.dart';
import '../../../providers/session_providers.dart';

/// Caso de uso "cambiar cuota". Registra el cambio con audit trail (historial)
/// e invalida las vistas dependientes. El formulario efímero vive en la View.
final changeTariffProvider = Provider<ChangeTariff>(ChangeTariff.new);

class ChangeTariff {
  ChangeTariff(this.ref);
  final Ref ref;

  /// Devuelve `true` si se guardó; `false` si el monto no es válido.
  Future<bool> call({
    required Committee committee,
    required String rawAmount,
    required BillingFrequency frequency,
    String? reason,
  }) async {
    final amount = double.tryParse(rawAmount.trim());
    if (amount == null || amount <= 0) return false;

    final user = ref.read(sessionProvider)!;
    final trimmedReason = reason?.trim();
    await ref.read(committeeRepositoryProvider).changeTariff(
          committee: committee,
          newAmount: amount,
          frequency: frequency,
          byUserId: user.id,
          reason: (trimmedReason == null || trimmedReason.isEmpty) ? null : trimmedReason,
        );
    ref.invalidate(activeCommitteeProvider);
    ref.invalidate(tariffHistoryProvider);
    return true;
  }
}
