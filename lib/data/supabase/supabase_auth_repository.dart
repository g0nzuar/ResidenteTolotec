import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/app_user.dart';
import '../../models/committee.dart';
import '../../models/enums.dart';
import '../../models/legal_document.dart';
import '../../models/join_request.dart';
import '../../models/meeting.dart';
import '../../models/my_data_export.dart';
import '../../models/staff_profile.dart';
import '../repositories/repositories.dart';

/// AuthRepository real contra Supabase Auth (correo + contraseña).
///
/// La identidad la maneja Supabase (`auth.users`); el perfil con rol/foto vive
/// en `public.users` (mismo `user_id` = `auth.uid()`), creado por un trigger al
/// registrarse. Ver migración `006_auth_linkage_and_rls`.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);
  final SupabaseClient _client;

  Future<AppUser> _profileFor(User authUser) async {
    final row = await _client.from('users').select().eq('user_id', authUser.id).maybeSingle();
    if (row != null) return AppUser.fromJson(row);
    // Aún sin fila de perfil (trigger pendiente): arma uno mínimo desde el auth.
    final meta = authUser.userMetadata ?? const {};
    return AppUser(
      id: authUser.id,
      phone: '',
      name: (meta['name'] as String?) ?? authUser.email ?? '',
      email: authUser.email,
      roleDefault: UserRole.fromValue((meta['role_default'] as String?) ?? 'admin'),
    );
  }

  @override
  Future<AppUser?> currentUser() async {
    var user = _client.auth.currentUser;
    if (user == null) {
      // Al arrancar, la sesión persistida puede tardar en recuperarse: espera el
      // primer evento de auth antes de decidir que no hay sesión (evita mandar
      // al login a alguien que sí la tenía guardada).
      try {
        final event = await _client.auth.onAuthStateChange.first
            .timeout(const Duration(seconds: 5));
        user = event.session?.user ?? _client.auth.currentUser;
      } catch (_) {/* sin evento: se valida abajo */}
    }
    if (user == null) return null;
    // Token vencido (la app estuvo cerrada un rato): refresca antes de tocar la
    // base, si no el select de abajo devuelve 401 y expulsaba al usuario.
    if (_client.auth.currentSession?.isExpired ?? false) {
      try {
        await _client.auth.refreshSession();
      } catch (_) {/* sin red: seguimos con el perfil mínimo */}
    }
    try {
      return await _profileFor(user);
    } catch (_) {
      // Sin red o token aún inválido: NO cerrar la sesión. Perfil mínimo desde
      // el auth local; los datos llegan de la caché offline y se refrescan solos.
      final meta = user.userMetadata ?? const {};
      return AppUser(
        id: user.id,
        phone: '',
        name: (meta['name'] as String?) ?? user.email ?? '',
        email: user.email,
        roleDefault: UserRole.fromValue((meta['role_default'] as String?) ?? 'admin'),
      );
    }
  }

  @override
  Future<AppUser> signIn({required String email, required String password}) async {
    final res = await _client.auth.signInWithPassword(email: email, password: password);
    final user = res.user;
    if (user == null) throw StateError('No se pudo iniciar sesión');
    return _profileFor(user);
  }

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
    required String name,
    UserRole role = UserRole.admin,
  }) async {
    final res = await _client.auth.signUp(
      email: email,
      password: password,
      data: {'name': name, 'role_default': role.value},
    );
    final user = res.user;
    if (user == null) throw StateError('No se pudo crear la cuenta');
    // Si "Confirm email" está activo, signUp NO devuelve sesión: el usuario debe
    // confirmar su correo antes de entrar. Sin sesión no hay JWT y el RLS
    // bloquearía todo, así que avisamos en vez de simular que entró.
    if (res.session == null) throw const EmailConfirmationRequired();
    return _profileFor(user);
  }

  @override
  Future<void> logout() => _client.auth.signOut();

  @override
  Future<AppUser> updateProfile({
    required String userId,
    String? name,
    String? email,
    String? photoUrl,
  }) async {
    final patch = <String, dynamic>{
      'name': ?name,
      'email': ?email,
      'photo_url': ?photoUrl,
    };
    final row = await _client.from('users').update(patch).eq('user_id', userId).select().single();
    return AppUser.fromJson(row);
  }

  @override
  Future<String> uploadAvatar({
    required String userId,
    required Uint8List bytes,
    required String fileExt,
  }) async {
    // Carpeta = userId (lo exige el RLS de Storage). upsert para reemplazar.
    final path = '$userId/avatar.$fileExt';
    final contentType = fileExt == 'png' ? 'image/png' : 'image/jpeg';
    await _client.storage.from('avatars').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(upsert: true, contentType: contentType),
        );
    // URL pública con cache-buster para que se refresque tras reemplazar.
    final url = _client.storage.from('avatars').getPublicUrl(path);
    return '$url?v=${DateTime.now().millisecondsSinceEpoch}';
  }

  @override
  Future<void> setActiveCommittee({required String userId, required String committeeId}) async {
    await _client.from('users').update({'active_committee_id': committeeId}).eq('user_id', userId);
  }

  @override
  Future<AppUser> updateReminderDays({required String userId, required int days}) async {
    final row = await _client
        .from('users')
        .update({'reminder_days_before': days})
        .eq('user_id', userId)
        .select()
        .single();
    return AppUser.fromJson(row);
  }

  @override
  Future<InviteAccountResult> inviteMemberAccount({
    required String committeeId,
    required String name,
    required String email,
  }) async {
    final res = await _client.functions.invoke('invite-member', body: {
      'committeeId': committeeId,
      'name': name,
      'email': email,
    });
    final data = res.data;
    if (data is Map && data['error'] != null) {
      throw StateError(data['error'].toString());
    }
    if (data is! Map) return const InviteAccountResult();
    return InviteAccountResult(
      tempPassword: data['tempPassword'] as String?,
      emailed: data['emailed'] as bool? ?? false,
      alreadyExisted: data['alreadyExisted'] as bool? ?? false,
    );
  }

  @override
  Future<void> sendPasswordResetCode({required String email}) async {
    // Envía el correo de recuperación; con la plantilla configurada incluye el
    // código de 6 dígitos (OTP) en vez de un enlace.
    await _client.auth.resetPasswordForEmail(email.trim());
  }

  @override
  Future<void> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    // Verifica el código (crea sesión temporal) y fija la nueva contraseña.
    await _client.auth.verifyOTP(
      type: OtpType.recovery,
      email: email.trim(),
      token: code.trim(),
    );
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  @override
  Future<List<AppUser>> listAllUsers() async {
    // El RLS (users_select_self con is_super_user()) deja ver todas las cuentas
    // solo al super usuario.
    final rows = await _client.from('users').select().order('name');
    return (rows as List).map((r) => AppUser.fromJson(r as Map<String, dynamic>)).toList();
  }

  @override
  Future<Map<String, int>> staffCountsByCommittee() async {
    // Mismo criterio que memberCountsByCommittee: el RLS (super usuario) deja
    // ver toda la tabla; se agrupa en cliente (volumen pequeño).
    final rows = await _client.from('committee_roles').select('committee_id, role').eq('role', 'vocal');
    final counts = <String, int>{};
    for (final r in rows as List) {
      final cid = (r as Map<String, dynamic>)['committee_id'] as String?;
      if (cid != null) counts[cid] = (counts[cid] ?? 0) + 1;
    }
    return counts;
  }

  @override
  Future<AppUser> adminUpdateUser({
    required String userId,
    String? name,
    String? email,
    String? phone,
    UserRole? role,
  }) async {
    final patch = <String, dynamic>{
      'name': ?name,
      'email': ?email,
      'phone': ?phone,
      'role_default': ?role?.value,
    };
    // El RLS (users_super_all) exige que quien llama sea super usuario.
    final row = await _client.from('users').update(patch).eq('user_id', userId).select().single();
    return AppUser.fromJson(row);
  }

  @override
  Future<AppUser> setUserSuspended({required String userId, required bool suspended}) async {
    // El RLS y la guarda `protect_user_columns` exigen super para tocar
    // suspended_at; el trigger congela sus inmuebles y le avisa.
    final row = await _client
        .from('users')
        .update({'suspended_at': suspended ? DateTime.now().toUtc().toIso8601String() : null})
        .eq('user_id', userId)
        .select()
        .single();
    return AppUser.fromJson(row);
  }

  @override
  Future<String> uploadIne({
    required String userId,
    required String side,
    required Uint8List bytes,
    required String fileExt,
  }) async {
    // Carpeta = userId (lo exige el RLS del bucket privado `ine`).
    final path = '$userId/$side.$fileExt';
    final contentType = fileExt == 'png' ? 'image/png' : 'image/jpeg';
    await _client.storage.from('ine').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(upsert: true, contentType: contentType),
        );
    return path;
  }

  @override
  Future<AppUser> submitIneForReview({
    required String userId,
    required String frontPath,
    required String backPath,
  }) async {
    final row = await _client
        .from('users')
        .update({
          'ine_front_path': frontPath,
          'ine_back_path': backPath,
          'ine_status': 'pending',
        })
        .eq('user_id', userId)
        .select()
        .single();
    return AppUser.fromJson(row);
  }

  @override
  Future<String> ineSignedUrl(String path) =>
      _client.storage.from('ine').createSignedUrl(path, 120);

  @override
  Future<AppUser> reviewIne({
    required String userId,
    required bool approved,
    String? reason,
  }) async {
    final patch = <String, dynamic>{
      'ine_status': approved ? 'approved' : 'rejected',
      'ine_reviewed_by': _client.auth.currentUser?.id,
      'ine_reviewed_at': DateTime.now().toUtc().toIso8601String(),
      'ine_reject_reason': approved ? null : reason,
    };
    // Al RECHAZAR se borran las imágenes de INE (minimización: no se conserva un
    // documento que no fue validado; el usuario las vuelve a subir al reintentar).
    // Al APROBAR se conservan como evidencia de qué identidad se validó.
    if (!approved) {
      final current = await _client
          .from('users')
          .select('ine_front_path, ine_back_path')
          .eq('user_id', userId)
          .maybeSingle();
      final paths = <String>[
        if (current?['ine_front_path'] is String) current!['ine_front_path'] as String,
        if (current?['ine_back_path'] is String) current!['ine_back_path'] as String,
      ];
      if (paths.isNotEmpty) {
        // Best-effort: si el objeto ya no existe, igual anulamos las rutas.
        try {
          await _client.storage.from('ine').remove(paths);
        } catch (_) {}
      }
      patch['ine_front_path'] = null;
      patch['ine_back_path'] = null;
    }
    final row = await _client
        .from('users')
        .update(patch)
        .eq('user_id', userId)
        .select()
        .single();
    return AppUser.fromJson(row);
  }

  @override
  Future<void> setCommitteeVerified({required String committeeId, required bool verified}) async {
    await _client.from('committees').update({
      'is_verified': verified,
      'verified_by': verified ? _client.auth.currentUser?.id : null,
      'verified_at': verified ? DateTime.now().toUtc().toIso8601String() : null,
    }).eq('committee_id', committeeId);
  }

  @override
  Future<List<LegalDocument>> legalDocuments() async {
    final rows = await _client.from('legal_documents').select();
    return (rows as List).map((r) => LegalDocument.fromJson(r as Map<String, dynamic>)).toList();
  }

  @override
  Future<LegalDocument> updateLegalDocument({
    required String docType,
    required String title,
    required String content,
  }) async {
    // Sube la versión en cada edición (para re-aceptación futura si se requiere).
    final current = await _client
        .from('legal_documents')
        .select('version')
        .eq('doc_type', docType)
        .maybeSingle();
    final nextVersion = ((current?['version'] as num?)?.toInt() ?? 0) + 1;
    final row = await _client
        .from('legal_documents')
        .update({
          'title': title,
          'content': content,
          'version': nextVersion,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
          'updated_by': _client.auth.currentUser?.id,
        })
        .eq('doc_type', docType)
        .select()
        .single();
    return LegalDocument.fromJson(row);
  }

  @override
  Future<void> acceptAllLegal({required String userId}) async {
    // El RLS exige user_id = auth.uid(). Si el token de la sesión expiró, el
    // insert devolvía 401; refrescamos la sesión y usamos el usuario real del
    // cliente para que el user_id siempre coincida con auth.uid().
    if (_client.auth.currentSession?.isExpired ?? false) {
      try {
        await _client.auth.refreshSession();
      } catch (_) {/* se valida abajo */}
    }
    final uid = _client.auth.currentUser?.id;
    if (uid == null) {
      throw StateError('Tu sesión no está activa. Vuelve a iniciar sesión para continuar.');
    }
    final docs = await legalDocuments();
    if (docs.isEmpty) return;
    final rows = [
      for (final d in docs) {'user_id': uid, 'doc_type': d.docType, 'version': d.version},
    ];
    await _client.from('legal_acceptances').insert(rows);
  }

  @override
  Future<bool> hasAcceptedLegal(String userId) async {
    final rows = await _client.from('legal_acceptances').select('doc_type').eq('user_id', userId);
    final types = {for (final r in rows as List) r['doc_type'] as String};
    return types.containsAll({'terms', 'privacy', 'contract'});
  }

  @override
  Future<List<StaffProfile>> committeeStaff(String committeeId) async {
    final rows = await _client.rpc('committee_staff', params: {'cid': committeeId});
    return (rows as List).map((r) => StaffProfile.fromJson(r as Map<String, dynamic>)).toList();
  }

  @override
  Future<List<DiscoverableCommittee>> discoverCommittees({String? state, String? search}) async {
    final rows = await _client.rpc('discover_committees', params: {
      'p_state': (state == null || state.isEmpty) ? null : state,
      'p_search': (search == null || search.isEmpty) ? null : search,
    });
    return (rows as List).map((r) => DiscoverableCommittee.fromJson(r as Map<String, dynamic>)).toList();
  }

  @override
  Future<void> requestToJoin({required String committeeId, String? name}) async {
    final uid = _client.auth.currentUser?.id;
    await _client.from('committee_join_requests').upsert({
      'committee_id': committeeId,
      'user_id': uid,
      'requester_name': name,
      'status': 'pending',
    }, onConflict: 'committee_id,user_id');
  }

  @override
  Future<List<Committee>> myMemberCommittees() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const [];
    final rows = await _client
        .from('committee_members')
        .select('committees(*)')
        .eq('user_id', uid);
    return (rows as List)
        .map((r) => (r as Map<String, dynamic>)['committees'])
        .whereType<Map<String, dynamic>>()
        .map(Committee.fromJson)
        .toList();
  }

  @override
  Future<void> unfollowCommittee(String committeeId) async {
    await _client.rpc('leave_committee', params: {'cid': committeeId});
  }

  @override
  Future<void> cancelJoinRequest(String committeeId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    await _client
        .from('committee_join_requests')
        .delete()
        .eq('committee_id', committeeId)
        .eq('user_id', uid);
  }

  @override
  Future<List<JoinRequest>> pendingJoinRequests(String committeeId) async {
    final rows = await _client
        .from('committee_join_requests')
        .select()
        .eq('committee_id', committeeId)
        .eq('status', 'pending')
        .order('created_at');
    return (rows as List).map((r) => JoinRequest.fromJson(r as Map<String, dynamic>)).toList();
  }

  @override
  Future<void> decideJoinRequest({
    required String requestId,
    required bool approved,
    required String byUserId,
  }) async {
    await _client.from('committee_join_requests').update({
      'status': approved ? 'approved' : 'rejected',
      'decided_at': DateTime.now().toUtc().toIso8601String(),
      'decided_by': byUserId,
    }).eq('request_id', requestId);
  }

  @override
  Future<Meeting> createMeeting(Meeting meeting) async {
    final row = await _client.from('meetings').insert(meeting.toJson()).select().single();
    return Meeting.fromJson(row);
  }

  @override
  Future<List<Meeting>> meetingsForCommittee(String committeeId) async {
    final rows = await _client
        .from('meetings')
        .select()
        .eq('committee_id', committeeId)
        .order('status') // 'active' < 'finished'
        .order('scheduled_at', ascending: false);
    return (rows as List).map((r) => Meeting.fromJson(r as Map<String, dynamic>)).toList();
  }

  @override
  Future<void> finishMeeting({required String meetingId, required List<String> attendedMemberIds}) async {
    if (attendedMemberIds.isNotEmpty) {
      await _client.from('meeting_attendance').upsert(
            [for (final id in attendedMemberIds) {'meeting_id': meetingId, 'member_id': id}],
            onConflict: 'meeting_id,member_id',
          );
    }
    await _client.from('meetings').update({
      'status': 'finished',
      'finished_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('meeting_id', meetingId);
  }

  @override
  Future<List<String>> meetingAttendance(String meetingId) async {
    final rows = await _client.from('meeting_attendance').select('member_id').eq('meeting_id', meetingId);
    return (rows as List).map((r) => (r as Map<String, dynamic>)['member_id'] as String).toList();
  }

  // ---- Derechos ARCO ----

  DateTime? _parseDate(Object? v) =>
      (v is String && v.isNotEmpty) ? DateTime.tryParse(v)?.toLocal() : null;

  @override
  Future<MyDataExport> exportMyData() async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) throw StateError('No hay sesión');
    final uid = authUser.id;
    final profile = await _profileFor(authUser);

    // Membresías del titular (padrón) con nombre del comité.
    final memberRows = await _client
        .from('committee_members')
        .select('member_id, address, status, committees(name)')
        .eq('user_id', uid);
    final memberships = <MyMembershipRow>[];
    final memberIds = <String>[];
    for (final r in (memberRows as List)) {
      final m = r as Map<String, dynamic>;
      memberIds.add(m['member_id'] as String);
      memberships.add(MyMembershipRow(
        committeeName: (m['committees'] as Map?)?['name'] as String? ?? '',
        address: m['address'] as String? ?? '',
        status: m['status'] as String? ?? '',
      ));
    }

    // Pagos y recibos del titular (solo los suyos, vía member_id).
    final payments = <MyPaymentRow>[];
    final receipts = <MyReceiptRow>[];
    if (memberIds.isNotEmpty) {
      final payRows = await _client
          .from('payments')
          .select('payment_date, amount, month_covered, payment_method, is_cancelled, committees(name)')
          .inFilter('member_id', memberIds)
          .order('payment_date', ascending: false);
      for (final r in (payRows as List)) {
        final p = r as Map<String, dynamic>;
        payments.add(MyPaymentRow(
          committeeName: (p['committees'] as Map?)?['name'] as String? ?? '',
          date: _parseDate(p['payment_date']),
          amount: (p['amount'] as num?)?.toDouble() ?? 0,
          monthCovered: p['month_covered'] as String? ?? '',
          method: p['payment_method'] as String? ?? '',
          cancelled: p['is_cancelled'] as bool? ?? false,
        ));
      }
      final recRows = await _client
          .from('receipts')
          .select('generated_at, description, acknowledged_at, committees(name)')
          .inFilter('member_id', memberIds)
          .order('generated_at', ascending: false);
      for (final r in (recRows as List)) {
        final rc = r as Map<String, dynamic>;
        receipts.add(MyReceiptRow(
          committeeName: (rc['committees'] as Map?)?['name'] as String? ?? '',
          date: _parseDate(rc['generated_at']),
          description: rc['description'] as String? ?? '',
          acknowledged: rc['acknowledged_at'] != null,
        ));
      }
    }

    // Consentimientos legales aceptados.
    final consentRows = await _client
        .from('legal_acceptances')
        .select('doc_type, version, accepted_at')
        .eq('user_id', uid)
        .order('accepted_at');
    final consents = [
      for (final r in (consentRows as List))
        MyConsentRow(
          docType: (r as Map<String, dynamic>)['doc_type'] as String? ?? '',
          version: (r['version'] as num?)?.toInt() ?? 0,
          acceptedAt: _parseDate(r['accepted_at']),
        ),
    ];

    // Marca el derecho de acceso ejercido.
    await _client.from('users').update({
      'data_exported_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('user_id', uid);

    return MyDataExport(
      profile: profile,
      memberships: memberships,
      payments: payments,
      receipts: receipts,
      consents: consents,
      generatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> deleteMyAccount() async {
    try {
      final res = await _client.functions.invoke('delete-account');
      final data = res.data;
      if (data is Map && data['code'] == 'owns_committee') {
        throw AccountOwnsCommitteeException(
            data['error']?.toString() ?? const AccountOwnsCommitteeException().message);
      }
      if (data is Map && data['error'] != null) {
        throw StateError(data['error'].toString());
      }
    } on FunctionException catch (e) {
      // Según la versión del SDK, un 4xx puede llegar como excepción.
      final details = e.details;
      if (details is Map && details['code'] == 'owns_committee') {
        throw AccountOwnsCommitteeException(
            details['error']?.toString() ?? const AccountOwnsCommitteeException().message);
      }
      final msg = (details is Map ? details['error']?.toString() : null) ?? 'No se pudo eliminar la cuenta';
      throw StateError(msg);
    }
    // Cuenta anonimizada y login deshabilitado: cerrar la sesión local.
    await _client.auth.signOut();
  }
}
