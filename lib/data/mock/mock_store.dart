import '../../models/app_user.dart';
import '../../models/committee.dart';
import '../../models/member.dart';
import '../../models/payment.dart';
import '../../models/expense.dart';
import '../../models/receipt.dart';
import '../../models/announcement.dart';
import '../../models/app_notification.dart';
import '../../models/anomaly_report.dart';
import '../../models/tariff_change.dart';
import '../../models/legal_document.dart';
import '../../models/meeting.dart';
import '../../models/enums.dart';

/// Almacén en memoria con datos de ejemplo.
///
/// Sustituye a los datos hardcodeados que tenía el dashboard de Copilot. Sirve
/// para desarrollar la UI sin backend. Se reemplaza por Supabase + caché local
/// más adelante (ver repositories.dart). Singleton para que todos los
/// repositorios mock compartan el mismo estado durante la sesión.
class MockStore {
  MockStore._() {
    _seed();
  }
  static final MockStore instance = MockStore._();

  final List<AppUser> users = [];
  final List<Committee> committees = [];
  final List<Member> members = [];
  final List<Payment> payments = [];
  final List<Receipt> receipts = [];
  final List<Expense> expenses = [];
  final List<Announcement> announcements = [];
  final List<AppNotification> notifications = [];
  final List<TariffChange> tariffHistory = [];
  final List<AnomalyReport> anomalies = [];

  /// Textos legales (Términos/Privacidad/Contrato) editables por el super usuario.
  final List<LegalDocument> legalDocuments = [
    const LegalDocument(docType: 'terms', title: 'Términos de servicio', content: ''),
    const LegalDocument(docType: 'privacy', title: 'Política de privacidad', content: ''),
    const LegalDocument(docType: 'contract', title: 'Deslinde de responsabilidad', content: ''),
  ];

  /// Usuarios que ya aceptaron los textos legales (demo).
  final Set<String> legalAcceptedUserIds = {};

  /// Reuniones y su asistencia (demo).
  final List<Meeting> meetings = [];
  final Map<String, Set<String>> attendanceByMeeting = {};

  /// Avisos marcados como vistos (demo: por el usuario en sesión).
  final Set<String> announcementReadIds = {};

  /// Usuario tesorero de ejemplo, sesión activa por defecto en modo mock.
  late final AppUser demoAdmin;

  void _seed() {
    demoAdmin = const AppUser(
      id: 'u-admin',
      phone: '5500000000',
      name: 'José Tesorero',
      photoUrl: 'https://example.com/photo.jpg',
      roleDefault: UserRole.admin,
      activeCommitteeId: 'c-1',
      ineStatus: IdentityStatus.approved,
    );
    users.add(demoAdmin);

    // Otras cuentas de ejemplo para la administración de perfiles del super usuario.
    users.addAll(const [
      AppUser(
        id: 'u-vocal',
        phone: '5500000001',
        name: 'Lucía Vocal',
        email: 'lucia@example.com',
        roleDefault: UserRole.vocal,
        activeCommitteeId: 'c-1',
        ineStatus: IdentityStatus.approved,
      ),
      AppUser(
        id: 'u-vecino',
        phone: '5500000002',
        name: 'María López',
        email: 'maria@example.com',
        roleDefault: UserRole.member,
        activeCommitteeId: 'c-1',
      ),
      AppUser(
        id: 'u-super',
        phone: '5500000099',
        name: 'José Administrador',
        email: 'jose@example.com',
        roleDefault: UserRole.admin,
        isSuperUser: true,
      ),
    ]);

    committees.add(const Committee(
      id: 'c-1',
      name: 'Comité de Agua La Esperanza',
      adminId: 'u-admin',
      tariffAmount: 150,
      location: 'Colonia La Esperanza, Toluca',
      bankAccount: '0123 4567 8901 2345',
      subscriptionTier: SubscriptionTier.free,
    ));

    final seedMembers = <Member>[
      const Member(id: 'm-1', committeeId: 'c-1', name: 'María López', serviceNumber: 1, monthsPastDue: 0),
      const Member(id: 'm-2', committeeId: 'c-1', name: 'Juan Pérez', serviceNumber: 2, monthsPastDue: 2, debtTotal: 300),
      const Member(id: 'm-3', committeeId: 'c-1', name: 'Rosa Méndez', serviceNumber: 3, monthsPastDue: 0),
      const Member(id: 'm-4', committeeId: 'c-1', name: 'Pedro Ramírez', serviceNumber: 4, monthsPastDue: 5, debtTotal: 750),
    ];
    members.addAll(seedMembers);

    payments.add(Payment(
      id: 'p-1',
      committeeId: 'c-1',
      memberId: 'm-1',
      amount: 150,
      paymentDate: DateTime.now(),
      monthCovered: _currentMonth(),
      registeredById: 'u-admin',
      syncedAt: DateTime.now(),
    ));

    receipts.add(Receipt(
      id: 'r-1',
      paymentId: 'p-1',
      committeeId: 'c-1',
      memberId: 'm-1',
      issuedByAdminId: 'u-admin',
      description: 'Cuota de agua',
      details: 'Pago correspondiente al periodo actual.',
      generatedAt: DateTime.now(),
      sentVia: 'whatsapp',
      sentAt: DateTime.now(),
    ));

    expenses.add(Expense(
      id: 'e-1',
      committeeId: 'c-1',
      category: ExpenseCategory.electricity,
      description: 'Luz de la bomba (junio)',
      amount: 1200,
      expenseDate: DateTime.now(),
      registeredById: 'u-admin',
    ));
    expenses.add(Expense(
      id: 'e-2',
      committeeId: 'c-1',
      category: ExpenseCategory.chlorine,
      description: 'Cloro para el tanque',
      amount: 450,
      expenseDate: DateTime.now(),
      registeredById: 'u-admin',
    ));

    announcements.add(Announcement(
      id: 'a-1',
      committeeId: 'c-1',
      title: 'Corte de agua programado',
      content: 'El sábado se suspende el servicio de 8am a 12pm por mantenimiento de la bomba.',
      createdById: 'u-admin',
      createdAt: DateTime.now(),
    ));
  }

  static String _currentMonth() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }
}
