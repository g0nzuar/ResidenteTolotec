/// Interfaces de la capa de datos.
///
/// Toda la app depende SOLO de estas abstracciones, nunca de una implementación
/// concreta. Hoy las cumple [InMemoryRepositories] (datos mock); al integrar
/// Supabase/Hive se crean nuevas implementaciones y se cambia el provider en
/// `lib/providers/repository_providers.dart` — sin tocar UI ni lógica.
///
/// Ver ANALISIS_ARQUITECTURA_MVP.md §2.2.
library;

import 'dart:typed_data';

import '../../models/app_user.dart';
import '../../models/bug_report.dart';
import '../../models/catalog_entry.dart';
import '../../models/committee.dart';
import '../../models/failure_type.dart';
import '../../models/finance_summary.dart';
import '../../models/member.dart';
import '../../models/my_data_export.dart';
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
import '../../models/staff_profile.dart';
import '../../models/join_request.dart';
import '../../models/meeting.dart';
import '../../models/enums.dart';

/// Resultado de crear la cuenta de app de un vecino (Edge Function `invite-member`).
class InviteAccountResult {
  const InviteAccountResult({
    this.tempPassword,
    this.emailed = false,
    this.alreadyExisted = false,
  });

  /// Contraseña temporal para la ficha por WhatsApp (null si la cuenta ya existía).
  final String? tempPassword;

  /// `true` si el correo de bienvenida se envió correctamente por SMTP.
  final bool emailed;

  /// `true` si el correo ya tenía cuenta y solo se vinculó al padrón.
  final bool alreadyExisted;
}

/// Se lanza cuando el registro fue exitoso pero la cuenta requiere confirmar el
/// correo antes de poder iniciar sesión (Supabase con "Confirm email" activado).
/// La UI debe pedir al usuario que confirme su correo y luego use "Entrar".
class EmailConfirmationRequired implements Exception {
  const EmailConfirmationRequired([this.message =
      'Te enviamos un correo para confirmar tu cuenta. Ábrelo, confírmala y luego entra.']);
  final String message;
  @override
  String toString() => message;
}

/// Se lanza al intentar eliminar la cuenta de un tesorero que aún administra un
/// comité: primero debe transferirlo o pedir al super usuario que lo elimine
/// (para no dejar el comité y su dinero huérfanos).
class AccountOwnsCommitteeException implements Exception {
  const AccountOwnsCommitteeException([this.message =
      'Administras un inmueble. Antes de eliminar tu cuenta, transfiere la administración o pide al superadmin que elimine el inmueble.']);
  final String message;
  @override
  String toString() => message;
}

/// Autenticación por correo + contraseña (Supabase Auth). El desbloqueo rápido
/// por huella/PIN se maneja aparte, sobre la sesión ya iniciada.
abstract interface class AuthRepository {
  /// Usuario en sesión, o null si no hay sesión activa.
  Future<AppUser?> currentUser();

  /// Inicia sesión con correo + contraseña. Devuelve el usuario o lanza si falla.
  Future<AppUser> signIn({required String email, required String password});

  /// Crea una cuenta nueva (correo + contraseña + nombre).
  Future<AppUser> signUp({
    required String email,
    required String password,
    required String name,
    UserRole role,
  });

  Future<void> logout();

  /// Persiste cambios del perfil del usuario (tabla `users`) y devuelve el
  /// usuario actualizado. En Supabase escribe en `public.users` (RLS: solo el
  /// propio usuario).
  Future<AppUser> updateProfile({
    required String userId,
    String? name,
    String? email,
    String? photoUrl,
  });

  /// Sube la foto de perfil a almacenamiento y devuelve su URL pública.
  /// La carpeta del objeto es el `userId` (RLS de Storage: cada quien la suya).
  Future<String> uploadAvatar({
    required String userId,
    required Uint8List bytes,
    required String fileExt,
  });

  /// Persiste el comité activo del usuario (multi-tenant). Debe sobrevivir al
  /// cierre de sesión/reinstalación para no caer de nuevo en el onboarding.
  Future<void> setActiveCommittee({required String userId, required String committeeId});

  /// Fija los días de anticipación de los recordatorios de vencimiento (global
  /// del administrador; columna `users.reminder_days_before`). Devuelve el
  /// usuario actualizado.
  Future<AppUser> updateReminderDays({required String userId, required int days});

  /// Crea la cuenta de app de un vecino (rol member) vía Edge Function segura y
  /// le envía el correo de invitación. Devuelve la contraseña temporal para la
  /// ficha por WhatsApp y si el correo se envió.
  Future<InviteAccountResult> inviteMemberAccount({
    required String committeeId,
    required String name,
    required String email,
  });

  /// Envía un código de 6 dígitos al correo para restablecer la contraseña.
  /// (Supabase Auth: correo de recuperación con OTP).
  Future<void> sendPasswordResetCode({required String email});

  /// Verifica el código de recuperación y fija la nueva contraseña. Lanza si el
  /// código es inválido o expiró.
  Future<void> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
  });

  /// Todas las cuentas de la app (solo super usuario; el RLS lo exige).
  /// Para la pantalla de administración de perfiles.
  Future<List<AppUser>> listAllUsers();

  /// Número de auxiliares (`committee_roles.role='vocal'`) por inmueble, en
  /// todo el sistema (solo super usuario). Para el desglose por rol en Global.
  Future<Map<String, int>> staffCountsByCommittee();

  /// El super usuario edita el perfil de OTRA cuenta: su rol y datos básicos
  /// (nombre, correo, teléfono). Nunca otorga ni quita el rol de Super usuario.
  /// El RLS (`users_super_all`) exige que quien llama sea super usuario.
  Future<AppUser> adminUpdateUser({
    required String userId,
    String? name,
    String? email,
    String? phone,
    UserRole? role,
  });

  /// El super usuario INHABILITA (`suspended`=true) o REACTIVA (`false`) a un
  /// administrador. Al inhabilitarlo, él y todos sus inmuebles quedan en solo
  /// lectura (el backend lo aplica vía RLS y le avisa). El RLS exige super.
  Future<AppUser> setUserSuspended({required String userId, required bool suspended});

  // ---- Verificación de identidad (INE) del staff ----

  /// Sube una imagen de la INE (un lado) al almacenamiento PRIVADO y devuelve la
  /// ruta del objeto. `side` = 'front' | 'back'.
  Future<String> uploadIne({
    required String userId,
    required String side,
    required Uint8List bytes,
    required String fileExt,
  });

  /// Marca la INE como enviada a revisión (estado `pending`) guardando las rutas.
  Future<AppUser> submitIneForReview({
    required String userId,
    required String frontPath,
    required String backPath,
  });

  /// URL firmada y temporal para que el super usuario vea una imagen de INE.
  Future<String> ineSignedUrl(String path);

  /// El super usuario aprueba o rechaza la INE de un usuario.
  Future<AppUser> reviewIne({
    required String userId,
    required bool approved,
    String? reason,
  });

  /// El super usuario marca un comité como verificado (o le quita la verificación).
  Future<void> setCommitteeVerified({required String committeeId, required bool verified});

  // ---- Textos legales (Términos / Privacidad / Contrato) ----

  /// Los 3 textos legales vigentes (lectura pública, para el registro).
  Future<List<LegalDocument>> legalDocuments();

  /// El super usuario edita un texto legal (sube su versión).
  Future<LegalDocument> updateLegalDocument({
    required String docType,
    required String title,
    required String content,
  });

  /// Registra que el usuario aceptó los 3 textos legales vigentes.
  Future<void> acceptAllLegal({required String userId});

  /// `true` si el usuario ya aceptó los textos legales (para invitados que no
  /// pasaron por el registro: se les pide en su primer inicio de sesión).
  Future<bool> hasAcceptedLegal(String userId);

  /// Datos públicos del staff (tesorero/vocal) de un comité, para que un vecino
  /// del mismo comité los vea (con badge de INE verificada).
  Future<List<StaffProfile>> committeeStaff(String committeeId);

  // ---- Seguir comités (vecino) ----

  /// Comités que un vecino puede descubrir y seguir, filtrables por estado/búsqueda.
  Future<List<DiscoverableCommittee>> discoverCommittees({String? state, String? search});

  /// El vecino solicita unirse a un comité (la aprueba el staff).
  Future<void> requestToJoin({required String committeeId, String? name});

  /// Comités a los que el vecino YA pertenece (para cambiar de comité activo).
  Future<List<Committee>> myMemberCommittees();

  /// El vecino deja de seguir un comité: desvincula su cuenta (la ficha y el
  /// historial se conservan en el padrón). Reversible.
  Future<void> unfollowCommittee(String committeeId);

  /// El vecino cancela su solicitud pendiente para unirse a un comité.
  Future<void> cancelJoinRequest(String committeeId);

  /// Solicitudes pendientes de un comité (vista del staff).
  Future<List<JoinRequest>> pendingJoinRequests(String committeeId);

  /// El staff aprueba o rechaza una solicitud (al aprobar, el trigger agrega al padrón).
  Future<void> decideJoinRequest({required String requestId, required bool approved, required String byUserId});

  // ---- Reuniones (vocal/tesorero) ----

  /// Convoca una reunión; el trigger notifica a los vecinos del comité.
  Future<Meeting> createMeeting(Meeting meeting);

  /// Reuniones del comité (activas primero).
  Future<List<Meeting>> meetingsForCommittee(String committeeId);

  /// Finaliza una reunión y guarda quiénes asistieron (para el reporte).
  Future<void> finishMeeting({required String meetingId, required List<String> attendedMemberIds});

  /// Ids de los miembros que asistieron a una reunión (para el reporte).
  Future<List<String>> meetingAttendance(String meetingId);

  // ---- Derechos ARCO / eliminación de cuenta (LFPDPPP) ----

  /// Reúne los datos personales del titular (perfil, membresías, pagos, recibos,
  /// consentimientos) para el **derecho de acceso/portabilidad**. Solo lee filas
  /// del propio usuario (RLS). Marca `users.data_exported_at`.
  Future<MyDataExport> exportMyData();

  /// Elimina la cuenta del usuario en sesión (**derecho de cancelación**):
  /// anonimiza su perfil, desvincula su ficha del padrón (que se conserva) y
  /// deshabilita el login, vía Edge Function `delete-account`. Lanza
  /// [AccountOwnsCommitteeException] si es tesorero de un comité. Tras el éxito
  /// cierra la sesión.
  Future<void> deleteMyAccount();
}

abstract interface class CommitteeRepository {
  /// Comités que administra/pertenece el usuario (multi-tenant).
  Future<List<Committee>> committeesForUser(String userId);

  /// Todos los comités (solo super usuario / auditoría global).
  Future<List<Committee>> all();

  Future<Committee?> byId(String committeeId);

  Future<Committee> create(Committee committee);

  Future<Committee> update(Committee committee);

  /// Cambia la cuota (y periodicidad) registrando el cambio en `tariff_history`.
  Future<Committee> changeTariff({
    required Committee committee,
    required double newAmount,
    required BillingFrequency frequency,
    required String byUserId,
    String? reason,
  });

  /// Historial de cambios de tarifa del comité (para explicarlos en asamblea).
  Future<List<TariffChange>> tariffHistory(String committeeId);

  /// Archiva un inmueble (baja lógica): se oculta de "Mis inmuebles" pero
  /// conserva su historial (audit trail inmutable). Reversible por el super.
  Future<void> archive(String committeeId);

  /// Borra por completo un inmueble VACÍO (sin residentes ni pagos). Si tiene
  /// datos, usar [archive] para no romper el historial de pagos.
  Future<void> delete(String committeeId);

  /// Resumen de recaudado/gastado para el residente (transparencia opcional,
  /// `share_finances`). El llamador decide si mostrarlo según ese flag; la
  /// implementación de Supabase además lo hace cumplir server-side (RLS/RPC).
  Future<FinanceSummary> financeSummary(String committeeId);
}

/// Catálogo de HABITACIONES/unidades de un inmueble (rentas). El staff lo
/// administra; se asignan a los residentes (`committee_members.room_id`).
abstract interface class RoomRepository {
  Future<List<Room>> byCommittee(String committeeId);
  Future<Room> add(Room room);
  Future<void> delete(String roomId);
}

/// Catálogos globales editables por el Superadmin: formas de pago y
/// categorías de gasto (antes ENUMs fijos — migración 069). "Eliminar" en la
/// UI es desactivar (`isActive=false`), nunca borrar de verdad, para no
/// romper el historial de pagos/gastos que ya usan ese `code`.
abstract interface class CatalogRepository {
  Future<List<CatalogEntry>> paymentMethods();
  Future<List<CatalogEntry>> expenseCategories();

  /// Inserta o actualiza (por `code`) una forma de pago.
  Future<CatalogEntry> upsertPaymentMethod(CatalogEntry entry);

  /// Inserta o actualiza (por `code`) una categoría de gasto.
  Future<CatalogEntry> upsertExpenseCategory(CatalogEntry entry);
}

/// Catálogo global de tipos de desperfecto sugeridos (editable por el
/// Superadmin). Solo alimenta sugerencias de UI: `anomaly_reports.failure_type`
/// sigue siendo texto libre, así que aquí sí se borra de verdad (sin FK).
abstract interface class FailureTypeRepository {
  Future<List<FailureType>> all();
  Future<FailureType> add(FailureType type);
  Future<void> delete(String id);
}

/// Reporte de error de la app (cualquier rol -> Superadmin). Sin acuse de
/// vuelta al usuario que reportó.
abstract interface class BugReportRepository {
  /// Sube la captura (si hay) y crea el reporte. [screenshot] ya viene
  /// comprimida (`ImageUtil.compressDocument`); esta función arma la ruta y
  /// llena `screenshotPath` antes de insertar.
  Future<BugReport> report(BugReport report, {Uint8List? screenshot});

  /// Todos los reportes del sistema (RLS: solo el Superadmin los ve todos).
  Future<List<BugReport>> all();

  Future<void> markAttended({required String bugReportId, required String byUserId});

  /// URL firmada de la captura (bucket privado `bug_reports`).
  Future<String> screenshotSignedUrl(String path);
}

abstract interface class MemberRepository {
  Future<List<Member>> byCommittee(String committeeId);

  /// Número de residentes por inmueble (mapa committeeId -> conteo). Solo super
  /// usuario (el RLS deja al super ver todo el padrón). Para el listado de admins.
  Future<Map<String, int>> memberCountsByCommittee();

  Future<Member> add(Member member);

  Future<Member> update(Member member);

  /// Fija/cambia la CUOTA de renta de un residente (monto, periodicidad, primer
  /// vencimiento y fin opcional) registrando el cambio en `tariff_history` con
  /// `member_id` (el trigger notifica al residente). Devuelve el residente
  /// actualizado. Ver CLAUDE.md > Cuota por residente.
  Future<Member> changeBilling({
    required Member member,
    required double newAmount,
    required BillingFrequency frequency,
    required DateTime nextDueDate,
    DateTime? endDate,
    required String byUserId,
    String? reason,
  });

  /// Historial de cambios de cuota de un residente (para su ficha/estado de cuenta).
  Future<List<TariffChange>> billingHistory(String memberId);

  /// Asigna (o desasigna, con `roomId` null) una habitación del catálogo al
  /// residente. Actualización dirigida de `room_id`. Requiere conexión.
  Future<Member> assignRoom({required Member member, String? roomId});
}

/// Imágenes del contrato firmado de un residente (bucket privado `contracts`).
/// El staff del inmueble las sube/borra; el residente dueño las consulta.
abstract interface class ContractRepository {
  /// Contratos (imágenes) de un residente, del más reciente al más antiguo.
  Future<List<Contract>> byMember(String memberId);

  /// Sube una imagen (ya comprimida por la UI) al bucket privado y registra la
  /// fila en `contracts`. `fileExt` = 'jpg' | 'png'.
  Future<Contract> upload({
    required String committeeId,
    required String memberId,
    required String uploadedById,
    required Uint8List bytes,
    required String fileExt,
  });

  /// URL firmada y temporal para mostrar la imagen del contrato.
  Future<String> signedUrl(String storagePath);

  /// Borra el contrato: el objeto de Storage y su fila (mismo criterio que INE).
  Future<void> delete(Contract contract);
}

abstract interface class PaymentRepository {
  /// Pagos de un comité, opcionalmente filtrados por periodo 'YYYY-MM'.
  Future<List<Payment>> byCommittee(String committeeId, {String? monthCovered});

  Future<List<Payment>> byMember(String memberId);

  /// Todos los pagos (solo super usuario / auditoría global).
  Future<List<Payment>> all();

  /// Registra un pago. Debe funcionar OFFLINE (queda `isPendingSync`).
  Future<Payment> register(Payment payment);

  /// Anula un pago (audit trail: no se borra). Ver [Payment.cancel].
  Future<Payment> cancel({required String paymentId, required String reason, required String byUserId});
}

abstract interface class ReceiptRepository {
  /// Recibos de un vecino (lo que ve en "Mis pagos").
  Future<List<Receipt>> byMember(String memberId);

  Future<Receipt?> byPayment(String paymentId);

  Future<Receipt> create(Receipt receipt);

  /// Registra el ACUSE RECIBIDO del vecino. Debe notificar al tesorero.
  Future<Receipt> acknowledge({required String receiptId, required String byUserId});
}

abstract interface class AnnouncementRepository {
  /// Avisos visibles de un comité (para el dashboard del vecino).
  Future<List<Announcement>> byCommittee(String committeeId);

  Future<Announcement> create(Announcement announcement);

  /// El usuario marca un aviso como visto (tabla `announcement_reads`).
  Future<void> markRead({
    required String announcementId,
    required String committeeId,
    required String userId,
  });

  /// Ids de los avisos que el usuario ya marcó como vistos (para mostrar "Visto").
  Future<Set<String>> readAnnouncementIds(String userId);
}

abstract interface class ExpenseRepository {
  Future<List<Expense>> byCommittee(String committeeId);
  Future<Expense> add(Expense expense);
}

abstract interface class NotificationRepository {
  Future<List<AppNotification>> forUser(String userId);

  Future<AppNotification> create(AppNotification notification);

  Future<AppNotification> markRead(String notificationId);

  /// Acuses de lectura de un aviso: quién lo recibió y si ya lo leyó (lo ve el
  /// tesorero/vocal). Vacío en mock.
  Future<List<NotificationReceipt>> announcementReads({
    required String committeeId,
    required String announcementId,
  });
}

/// Reportes de anomalías (el vecino reporta; el tesorero/vocal atienden).
abstract interface class AnomalyRepository {
  /// El vecino crea un reporte. Notifica al staff (trigger en el backend).
  Future<AnomalyReport> report(AnomalyReport anomaly);

  /// Reportes del comité (para el staff): pendientes primero.
  Future<List<AnomalyReport>> byCommittee(String committeeId);

  /// Marca un reporte como atendido.
  Future<AnomalyReport> markAttended({required String anomalyId, required String byUserId});
}
