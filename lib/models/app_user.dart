import 'enums.dart';

/// Usuario de la app (tesorero, vocal, vecino o super usuario).
///
/// Corresponde a la tabla `users` de Supabase. La identificación es por
/// teléfono + PIN de 4 dígitos (no OAuth). `photoUrl` es obligatorio tras el
/// onboarding (ver brief/RESUMEN_EJECUTIVO §1).
class AppUser {
  const AppUser({
    required this.id,
    required this.phone,
    required this.name,
    this.email,
    this.photoUrl,
    this.roleDefault = UserRole.member,
    this.activeCommitteeId,
    this.isSuperUser = false,
    this.ineStatus = IdentityStatus.none,
    this.ineFrontPath,
    this.ineBackPath,
    this.ineRejectReason,
    this.reminderDaysBefore = 3,
    this.suspendedAt,
    this.createdAt,
    this.lastLogin,
  });

  final String id;
  final String phone;
  final String name;
  final String? email;
  final String? photoUrl;
  final UserRole roleDefault;
  final String? activeCommitteeId;

  /// `true` solo para José (acceso global de auditoría). Ver CLAUDE.md > Roles.
  final bool isSuperUser;

  /// Estado de verificación de identidad (INE). Solo relevante para staff.
  final IdentityStatus ineStatus;
  final String? ineFrontPath;
  final String? ineBackPath;
  final String? ineRejectReason;

  /// Días de anticipación con que se avisa el vencimiento de renta. GLOBAL del
  /// administrador (default 3). La periodicidad Diaria lo ignora (avisa el día).
  /// Solo relevante para admins. Ver CLAUDE.md > Recordatorios de vencimiento.
  final int reminderDaysBefore;

  /// Si no es null, el super usuario INHABILITÓ la cuenta: el admin y todos sus
  /// inmuebles quedan en SOLO LECTURA (como fin de prueba). Ver migr. 063.
  final DateTime? suspendedAt;

  final DateTime? createdAt;
  final DateTime? lastLogin;

  bool get isSuspended => suspendedAt != null;

  bool get hasProfilePhoto => photoUrl != null && photoUrl!.isNotEmpty;

  /// Roles que manejan dinero y deben verificar su INE.
  bool get isStaff => roleDefault == UserRole.admin || roleDefault == UserRole.vocal;

  bool get ineApproved => ineStatus == IdentityStatus.approved;
  bool get ineSubmitted =>
      (ineFrontPath != null && ineFrontPath!.isNotEmpty) &&
      (ineBackPath != null && ineBackPath!.isNotEmpty);

  /// Staff que aún NO puede operar: maneja dinero pero no tiene la INE aprobada.
  /// El super usuario nunca está bloqueado.
  bool get isBlockedStaff => isStaff && !isSuperUser && !ineApproved;

  AppUser copyWith({
    String? phone,
    String? name,
    String? email,
    String? photoUrl,
    UserRole? roleDefault,
    String? activeCommitteeId,
    IdentityStatus? ineStatus,
    String? ineFrontPath,
    String? ineBackPath,
    String? ineRejectReason,
    int? reminderDaysBefore,
    Object? suspendedAt = _sentinel,
  }) {
    return AppUser(
      id: id,
      phone: phone ?? this.phone,
      name: name ?? this.name,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      roleDefault: roleDefault ?? this.roleDefault,
      activeCommitteeId: activeCommitteeId ?? this.activeCommitteeId,
      isSuperUser: isSuperUser,
      ineStatus: ineStatus ?? this.ineStatus,
      ineFrontPath: ineFrontPath ?? this.ineFrontPath,
      ineBackPath: ineBackPath ?? this.ineBackPath,
      ineRejectReason: ineRejectReason ?? this.ineRejectReason,
      reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
      suspendedAt: suspendedAt == _sentinel ? this.suspendedAt : suspendedAt as DateTime?,
      createdAt: createdAt,
      lastLogin: lastLogin,
    );
  }

  static const _sentinel = Object();

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['user_id'] as String,
        phone: json['phone'] as String? ?? '',
        name: json['name'] as String? ?? '',
        email: json['email'] as String?,
        photoUrl: json['photo_url'] as String?,
        roleDefault: UserRole.fromValue(json['role_default'] as String? ?? 'member'),
        activeCommitteeId: json['active_committee_id'] as String?,
        isSuperUser: json['is_super_user'] as bool? ?? false,
        ineStatus: IdentityStatus.fromValue(json['ine_status'] as String? ?? 'none'),
        ineFrontPath: json['ine_front_path'] as String?,
        ineBackPath: json['ine_back_path'] as String?,
        ineRejectReason: json['ine_reject_reason'] as String?,
        reminderDaysBefore: (json['reminder_days_before'] as num?)?.toInt() ?? 3,
        suspendedAt: _parseDate(json['suspended_at']),
        createdAt: _parseDate(json['created_at']),
        lastLogin: _parseDate(json['last_login']),
      );

  Map<String, dynamic> toJson() => {
        'user_id': id,
        'phone': phone,
        'name': name,
        'email': email,
        'photo_url': photoUrl,
        'role_default': roleDefault.value,
        'active_committee_id': activeCommitteeId,
        'is_super_user': isSuperUser,
        'created_at': createdAt?.toUtc().toIso8601String(),
        'last_login': lastLogin?.toUtc().toIso8601String(),
      };
}

DateTime? _parseDate(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
