import 'app_user.dart';

/// Paquete de datos personales del titular, para el **derecho de acceso**
/// (ARCO / LFPDPPP). Lo arma `AuthRepository.exportMyData()` leyendo solo las
/// filas del propio usuario (permitido por RLS) y lo renderiza `PdfService`.
class MyDataExport {
  const MyDataExport({
    required this.profile,
    required this.memberships,
    required this.payments,
    required this.receipts,
    required this.consents,
    required this.generatedAt,
  });

  final AppUser profile;
  final List<MyMembershipRow> memberships;
  final List<MyPaymentRow> payments;
  final List<MyReceiptRow> receipts;
  final List<MyConsentRow> consents;
  final DateTime generatedAt;
}

/// Ficha del titular en el padrón de un comité.
class MyMembershipRow {
  const MyMembershipRow({
    required this.committeeName,
    required this.address,
    required this.status,
  });
  final String committeeName;
  final String address;
  final String status;
}

/// Un pago registrado a nombre del titular.
class MyPaymentRow {
  const MyPaymentRow({
    required this.committeeName,
    required this.date,
    required this.amount,
    required this.monthCovered,
    required this.method,
    required this.cancelled,
  });
  final String committeeName;
  final DateTime? date;
  final double amount;
  final String monthCovered;
  final String method;
  final bool cancelled;
}

/// Un recibo emitido al titular.
class MyReceiptRow {
  const MyReceiptRow({
    required this.committeeName,
    required this.date,
    required this.description,
    required this.acknowledged,
  });
  final String committeeName;
  final DateTime? date;
  final String description;
  final bool acknowledged;
}

/// Un consentimiento legal aceptado por el titular.
class MyConsentRow {
  const MyConsentRow({
    required this.docType,
    required this.version,
    required this.acceptedAt,
  });
  final String docType;
  final int version;
  final DateTime? acceptedAt;
}
