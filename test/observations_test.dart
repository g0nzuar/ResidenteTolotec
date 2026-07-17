import 'package:flutter_test/flutter_test.dart';

import 'package:inquilino_tolotec/core/format.dart';
import 'package:inquilino_tolotec/core/validators.dart';
import 'package:inquilino_tolotec/core/pdf/pdf_service.dart';
import 'package:inquilino_tolotec/core/widgets/phone_field.dart';
import 'package:inquilino_tolotec/data/mock/in_memory_repositories.dart';
import 'package:inquilino_tolotec/models/enums.dart';
import 'package:inquilino_tolotec/models/member.dart';
import 'package:inquilino_tolotec/models/app_notification.dart';
import 'package:inquilino_tolotec/models/app_user.dart';

void main() {
  group('Validators', () {
    test('correo válido / inválido', () {
      expect(Validators.isValidEmail('a@b.com'), isTrue);
      expect(Validators.isValidEmail('mal correo'), isFalse);
      expect(Validators.isValidEmail('a@b'), isFalse);
      expect(Validators.emailError('', required: false), isNull);
      expect(Validators.emailError('', required: true), isNotNull);
    });

    test('teléfono debe tener 10 dígitos', () {
      expect(Validators.isValidPhone('7225211951'), isTrue);
      expect(Validators.isValidPhone('722 521 1951'), isTrue); // ignora separadores
      expect(Validators.isValidPhone('123'), isFalse);
      expect(Validators.phoneError('123'), isNotNull);
      expect(Validators.phoneError('', required: false), isNull);
    });
  });

  group('Teléfono internacional', () {
    test('compose une lada + número en dígitos', () {
      expect(composeInternationalPhone('+52', '722 521 1951'), '527225211951');
      expect(composeInternationalPhone('+1', '5551234567'), '15551234567');
    });

    test('split reconoce la lada y devuelve los 10 dígitos nacionales', () {
      final mx = splitInternationalPhone('527225211951');
      expect(mx.dialCode, '+52');
      expect(mx.localNumber, '7225211951');

      final us = splitInternationalPhone('15551234567');
      expect(us.dialCode, '+1');
      expect(us.localNumber, '5551234567');

      // round-trip
      const original = '527225211951';
      final s = splitInternationalPhone(original);
      expect(composeInternationalPhone(s.dialCode, s.localNumber), original);
    });
  });

  group('Archivar vecino', () {
    test('marcar inactivo lo conserva pero con estado inactive', () async {
      final repo = InMemoryMemberRepository();
      final m = await repo.add(const Member(
        id: 'mm-1',
        committeeId: 'c-1',
        name: 'Prueba',
        serviceNumber: 99,
        address: 'Calle 1',
      ));
      await repo.update(m.copyWith(status: MemberStatus.inactive));
      final list = await repo.byCommittee('c-1');
      final found = list.firstWhere((e) => e.id == 'mm-1');
      expect(found.status, MemberStatus.inactive);
    });
  });

  group('Acuse de avisos (mock)', () {
    test('markRead registra el id y readAnnouncementIds lo devuelve', () async {
      final repo = InMemoryAnnouncementRepository();
      expect(await repo.readAnnouncementIds('u-1'), isEmpty);
      await repo.markRead(announcementId: 'a-1', committeeId: 'c-1', userId: 'u-1');
      final ids = await repo.readAnnouncementIds('u-1');
      expect(ids, contains('a-1'));
    });
  });

  group('Recuperar contraseña por código (mock)', () {
    test('un código de 6 dígitos es aceptado', () async {
      final repo = InMemoryAuthRepository();
      await repo.sendPasswordResetCode(email: 'a@b.com');
      // No lanza con 6 dígitos.
      await repo.resetPasswordWithCode(
          email: 'a@b.com', code: '123456', newPassword: 'nueva123');
    });

    test('un código con longitud distinta a 6 es rechazado', () async {
      final repo = InMemoryAuthRepository();
      expect(
        () => repo.resetPasswordWithCode(
            email: 'a@b.com', code: '123', newPassword: 'nueva123'),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('Formato de fecha/hora en español', () {
    test('formatDate y formatDateTime usan meses en español y 12 horas', () {
      // DateTime local: toLocal() es identidad, así que es estable en CI.
      final d = DateTime(2026, 6, 28, 15, 45);
      expect(formatDate(d), '28 jun 2026');
      expect(formatDateTime(d), '28 jun 2026, 3:45 p.m.');
      expect(formatDateTime(DateTime(2026, 1, 5, 0, 5)), '5 ene 2026, 12:05 a.m.');
      expect(formatDate(null), '—');
    });
  });

  group('Administración de cuentas (super usuario, mock)', () {
    test('listAllUsers devuelve las cuentas sembradas', () async {
      final repo = InMemoryAuthRepository();
      final users = await repo.listAllUsers();
      expect(users.length, greaterThanOrEqualTo(4));
    });

    test('adminUpdateUser cambia el rol y los datos básicos', () async {
      final repo = InMemoryAuthRepository();
      final updated = await repo.adminUpdateUser(
        userId: 'u-vecino',
        name: 'María L. Actualizada',
        role: UserRole.vocal,
      );
      expect(updated.roleDefault, UserRole.vocal);
      expect(updated.name, 'María L. Actualizada');
      // Persistió en el store compartido.
      final again = (await repo.listAllUsers()).firstWhere((u) => u.id == 'u-vecino');
      expect(again.roleDefault, UserRole.vocal);
    });

    test('setUserSuspended inhabilita al admin y congela sus inmuebles', () async {
      final auth = InMemoryAuthRepository();
      final committees = InMemoryCommitteeRepository();

      final suspended = await auth.setUserSuspended(userId: 'u-admin', suspended: true);
      expect(suspended.isSuspended, isTrue);
      // Sus inmuebles quedan congelados (solo lectura).
      expect((await committees.byId('c-1'))!.frozen, isTrue);

      // Reactivar limpia ambos.
      final active = await auth.setUserSuspended(userId: 'u-admin', suspended: false);
      expect(active.isSuspended, isFalse);
      expect((await committees.byId('c-1'))!.frozen, isFalse);
    });

    test('memberCountsByCommittee agrupa residentes por inmueble', () async {
      final members = InMemoryMemberRepository();
      final counts = await members.memberCountsByCommittee();
      final ownCount = (await members.byCommittee('c-1')).length;
      expect(counts['c-1'], ownCount);
    });
  });

  group('Verificación anti-fraude', () {
    test('isBlockedStaff: staff sin INE aprobada bloqueado; super/vecino no', () {
      const staffNone = AppUser(id: 'x', phone: '', name: 'T', roleDefault: UserRole.admin);
      expect(staffNone.isBlockedStaff, isTrue);
      const staffOk = AppUser(
          id: 'x', phone: '', name: 'T', roleDefault: UserRole.admin, ineStatus: IdentityStatus.approved);
      expect(staffOk.isBlockedStaff, isFalse);
      const vecino = AppUser(id: 'x', phone: '', name: 'V', roleDefault: UserRole.member);
      expect(vecino.isBlockedStaff, isFalse);
      const superU = AppUser(id: 'x', phone: '', name: 'S', roleDefault: UserRole.admin, isSuperUser: true);
      expect(superU.isBlockedStaff, isFalse);
    });

    test('submit + reviewIne aprueba la INE (mock)', () async {
      final repo = InMemoryAuthRepository();
      final pending = await repo.submitIneForReview(userId: 'u-vocal', frontPath: 'f', backPath: 'b');
      expect(pending.ineStatus, IdentityStatus.pending);
      final approved = await repo.reviewIne(userId: 'u-vocal', approved: true);
      expect(approved.ineApproved, isTrue);
    });

    test('setCommitteeVerified marca el comité (mock)', () async {
      await InMemoryAuthRepository().setCommitteeVerified(committeeId: 'c-1', verified: true);
      final committees = await InMemoryCommitteeRepository().all();
      expect(committees.firstWhere((c) => c.id == 'c-1').isVerified, isTrue);
    });

    test('aceptación de textos legales se registra (mock)', () async {
      final repo = InMemoryAuthRepository();
      expect(await repo.hasAcceptedLegal('u-vecino'), isFalse);
      await repo.acceptAllLegal(userId: 'u-vecino');
      expect(await repo.hasAcceptedLegal('u-vecino'), isTrue);
    });
  });

  group('Tipos de notificación nuevos', () {
    test('los valores nuevos del enum se mapean desde Postgres', () {
      expect(NotificationType.fromValue('payment_cancelled'),
          NotificationType.paymentCancelled);
      expect(NotificationType.fromValue('anomaly_attended'),
          NotificationType.anomalyAttended);
      expect(NotificationType.fromValue('announcement_read'),
          NotificationType.announcementRead);
      // Desconocido cae en un valor por defecto (no truena).
      expect(NotificationType.fromValue('xyz'), NotificationType.newAnnouncement);
    });

    test('tipos de verificación (INE/comité) se mapean', () {
      expect(NotificationType.fromValue('ine_submitted'), NotificationType.ineSubmitted);
      expect(NotificationType.fromValue('ine_approved'), NotificationType.ineApproved);
      expect(NotificationType.fromValue('ine_rejected'), NotificationType.ineRejected);
      expect(NotificationType.fromValue('committee_pending'), NotificationType.committeePending);
      expect(NotificationType.fromValue('committee_verified'), NotificationType.committeeVerified);
    });
  });

  group('Derechos ARCO (LFPDPPP)', () {
    test('exportMyData (mock) devuelve el perfil del titular', () async {
      final auth = InMemoryAuthRepository();
      final export = await auth.exportMyData();
      expect(export.profile.name, isNotEmpty);
      expect(export.generatedAt, isNotNull);
    });

    test('deleteMyAccount (mock) se completa sin lanzar', () async {
      final auth = InMemoryAuthRepository();
      await expectLater(auth.deleteMyAccount(), completes);
    });

    test('el PDF de exportación de datos genera bytes', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final auth = InMemoryAuthRepository();
      final export = await auth.exportMyData();
      final bytes = await PdfService.buildDataExport(export);
      expect(bytes.lengthInBytes, greaterThan(0));
    });
  });
}
