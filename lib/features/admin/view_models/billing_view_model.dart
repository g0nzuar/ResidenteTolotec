import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/enums.dart';
import '../../../models/member.dart';
import '../../../providers/data_providers.dart';
import '../../../providers/repository_providers.dart';
import '../../../providers/session_providers.dart';

/// Caso de uso "fijar/cambiar la cuota de renta de un residente". Registra el
/// cambio con audit trail (historial por residente) y el backend notifica al
/// residente. El formulario efímero vive en la View. Ver CLAUDE.md > Cuota por
/// residente.
final changeBillingProvider = Provider<ChangeBilling>(ChangeBilling.new);

/// Resultado de validar/guardar una cuota, para que la UI dé un mensaje claro.
enum ChangeBillingResult { ok, invalidAmount, endBeforeStart }

class ChangeBilling {
  ChangeBilling(this.ref);
  final Ref ref;

  Future<ChangeBillingResult> call({
    required Member member,
    required String rawAmount,
    required BillingFrequency frequency,
    required DateTime nextDueDate,
    DateTime? endDate,
    String? reason,
  }) async {
    final amount = double.tryParse(rawAmount.trim().replaceAll(',', '.'));
    if (amount == null || amount <= 0) return ChangeBillingResult.invalidAmount;
    if (endDate != null && endDate.isBefore(nextDueDate)) {
      return ChangeBillingResult.endBeforeStart;
    }

    final user = ref.read(sessionProvider)!;
    final trimmed = reason?.trim();
    await ref.read(memberRepositoryProvider).changeBilling(
          member: member,
          newAmount: amount,
          frequency: frequency,
          nextDueDate: nextDueDate,
          endDate: endDate,
          byUserId: user.id,
          reason: (trimmed == null || trimmed.isEmpty) ? null : trimmed,
        );
    ref.invalidate(membersProvider);
    ref.invalidate(memberBillingHistoryProvider(member.id));
    return ChangeBillingResult.ok;
  }
}
