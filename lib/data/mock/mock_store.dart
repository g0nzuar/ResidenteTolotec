import '../../models/app_user.dart';
import '../../models/bug_report.dart';
import '../../models/catalog_entry.dart';
import '../../models/committee.dart';
import '../../models/failure_type.dart';
import '../../models/member.dart';
import '../../models/payment.dart';
import '../../models/expense.dart';
import '../../models/receipt.dart';
import '../../models/announcement.dart';
import '../../models/app_notification.dart';
import '../../models/anomaly_report.dart';
import '../../models/tariff_change.dart';
import '../../models/contract.dart';
import '../../models/room.dart';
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
  final List<Contract> contracts = [];
  final List<Room> rooms = [];
  final List<AnomalyReport> anomalies = [];
  final List<BugReport> bugReports = [];

  /// Textos legales (Términos/Privacidad/Contrato) editables por el super usuario.
  final List<LegalDocument> legalDocuments = [
    const LegalDocument(docType: 'terms', title: 'Términos de servicio', content: ''),
    const LegalDocument(docType: 'privacy', title: 'Política de privacidad', content: ''),
    const LegalDocument(docType: 'contract', title: 'Deslinde de responsabilidad', content: ''),
  ];

  /// Usuarios que ya aceptaron los textos legales (demo).
  final Set<String> legalAcceptedUserIds = {};

  /// Catálogos editables por el Superadmin (migración 069). Mismos valores
  /// default que la migración SQL, para que mock y Supabase arranquen igual.
  final List<CatalogEntry> paymentMethods = [
    const CatalogEntry(code: 'cash', label: 'Efectivo', sortOrder: 0),
    const CatalogEntry(code: 'transfer', label: 'Transferencia', sortOrder: 1),
    const CatalogEntry(code: 'check', label: 'Cheque', sortOrder: 2),
  ];
  final List<CatalogEntry> expenseCategories = [
    const CatalogEntry(code: 'chlorine', label: 'Cloro', icon: 'science_outlined', sortOrder: 0),
    const CatalogEntry(code: 'electricity', label: 'Electricidad', icon: 'bolt_outlined', sortOrder: 1),
    const CatalogEntry(code: 'maintenance', label: 'Mantenimiento', icon: 'build_outlined', sortOrder: 2),
    const CatalogEntry(
        code: 'labor', label: 'Fontanero / mano de obra', icon: 'engineering_outlined', sortOrder: 3),
    const CatalogEntry(code: 'other', label: 'Otro', icon: 'receipt_long_outlined', sortOrder: 4),
  ];
  final List<FailureType> failureTypes = [
    const FailureType(id: 'ft-1', name: 'Fuga de agua', sortOrder: 0),
    const FailureType(id: 'ft-2', name: 'Falla eléctrica', sortOrder: 1),
    const FailureType(id: 'ft-3', name: 'Plomería o drenaje', sortOrder: 2),
    const FailureType(id: 'ft-4', name: 'Cerradura o puerta', sortOrder: 3),
    const FailureType(id: 'ft-5', name: 'Humedad o moho', sortOrder: 4),
    const FailureType(id: 'ft-6', name: 'Plaga', sortOrder: 5),
    const FailureType(id: 'ft-7', name: 'Otro', sortOrder: 6),
  ];

  /// Reuniones y su asistencia (demo).
  final List<Meeting> meetings = [];
  final Map<String, Set<String>> attendanceByMeeting = {};

  /// Avisos marcados como vistos (demo: por el usuario en sesión).
  final Set<String> announcementReadIds = {};

  /// Usuario EN SESIÓN del modo demo. Arranca como SUPER USUARIO para poder
  /// probar "Ver la app como…" (previsualizar cada rol sin cerrar sesión). Es
  /// MUTABLE: los cambios de perfil/ajustes se guardan aquí durante la sesión.
  /// (El mock no persiste al cerrar la app; la persistencia real es del backend.)
  late AppUser session;

  /// Administrador de ejemplo del inmueble `c-1` (autor de los datos sembrados).
  late final AppUser demoAdmin;

  void _seed() {
    demoAdmin = const AppUser(
      id: 'u-admin',
      phone: '5500000000',
      name: 'José Administrador',
      photoUrl: 'https://example.com/photo.jpg',
      roleDefault: UserRole.admin,
      activeCommitteeId: 'c-1',
      ineStatus: IdentityStatus.approved,
    );

    // Sesión demo = super usuario (con inmueble activo para que "Ver como
    // Administrador/Residente" muestre datos reales del inmueble c-1).
    session = const AppUser(
      id: 'u-super',
      phone: '5500000099',
      name: 'Carlos (Super usuario)',
      email: 'carlos.gonzuar@gmail.com',
      roleDefault: UserRole.admin,
      activeCommitteeId: 'c-1',
      isSuperUser: true,
      ineStatus: IdentityStatus.approved,
    );

    users.addAll([
      demoAdmin,
      const AppUser(
        id: 'u-vocal',
        phone: '5500000001',
        name: 'Lucía Auxiliar',
        email: 'lucia@example.com',
        roleDefault: UserRole.vocal,
        activeCommitteeId: 'c-1',
        ineStatus: IdentityStatus.approved,
      ),
      const AppUser(
        id: 'u-vecino',
        phone: '5500000002',
        name: 'María López',
        email: 'maria@example.com',
        roleDefault: UserRole.member,
        activeCommitteeId: 'c-1',
      ),
      session,
    ]);

    committees.add(const Committee(
      id: 'c-1',
      name: 'Departamentos La Esperanza',
      adminId: 'u-admin',
      tariffAmount: 0, // la cuota es por residente (ver ficha)
      location: 'Av. Reforma 123, Col. Centro, Toluca',
      bankAccount: '0123 4567 8901 2345',
      subscriptionTier: SubscriptionTier.free,
    ));

    rooms.addAll(const [
      Room(id: 'room-1', committeeId: 'c-1', name: 'Depto 1A'),
      Room(id: 'room-2', committeeId: 'c-1', name: 'Depto 1B'),
      Room(id: 'room-3', committeeId: 'c-1', name: 'Depto 2A'),
    ]);

    final now = DateTime.now();
    DateTime due(int day) => DateTime(now.year, now.month, day);
    final seedMembers = <Member>[
      Member(id: 'm-1', committeeId: 'c-1', name: 'María López', serviceNumber: 1, monthsPastDue: 0,
          billingAmount: 3500, billingFrequency: BillingFrequency.monthly, nextDueDate: due(5), roomId: 'room-1'),
      Member(id: 'm-2', committeeId: 'c-1', name: 'Juan Pérez', serviceNumber: 2, monthsPastDue: 2, debtTotal: 7000,
          billingAmount: 3500, billingFrequency: BillingFrequency.monthly, nextDueDate: due(1), roomId: 'room-2'),
      const Member(id: 'm-3', committeeId: 'c-1', name: 'Rosa Méndez', serviceNumber: 3, monthsPastDue: 0),
      Member(id: 'm-4', committeeId: 'c-1', name: 'Pedro Ramírez', serviceNumber: 4, monthsPastDue: 5, debtTotal: 17500,
          billingAmount: 3500, billingFrequency: BillingFrequency.monthly, nextDueDate: due(10)),
    ];
    members.addAll(seedMembers);

    payments.add(Payment(
      id: 'p-1',
      committeeId: 'c-1',
      memberId: 'm-1',
      amount: 3500,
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
      description: 'Cuota de renta',
      details: 'Pago correspondiente al periodo actual.',
      generatedAt: DateTime.now(),
      sentVia: 'whatsapp',
      sentAt: DateTime.now(),
    ));

    expenses.add(Expense(
      id: 'e-1',
      committeeId: 'c-1',
      category: 'electricity',
      description: 'Luz de áreas comunes',
      amount: 1200,
      expenseDate: DateTime.now(),
      registeredById: 'u-admin',
    ));
    expenses.add(Expense(
      id: 'e-2',
      committeeId: 'c-1',
      category: 'maintenance',
      description: 'Reparación de plomería',
      amount: 450,
      expenseDate: DateTime.now(),
      registeredById: 'u-admin',
    ));

    announcements.add(Announcement(
      id: 'a-1',
      committeeId: 'c-1',
      title: 'Recordatorio de renta',
      content: 'Les recordamos que la renta de este mes vence el día 5. ¡Gracias por su puntualidad!',
      createdById: 'u-admin',
      createdAt: DateTime.now(),
    ));
  }

  static String _currentMonth() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }
}
