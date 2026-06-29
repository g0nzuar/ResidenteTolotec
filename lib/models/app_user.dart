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
  final DateTime? createdAt;
  final DateTime? lastLogin;

  bool get hasProfilePhoto => photoUrl != null && photoUrl!.isNotEmpty;

  AppUser copyWith({
    String? phone,
    String? name,
    String? email,
    String? photoUrl,
    UserRole? roleDefault,
    String? activeCommitteeId,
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
      createdAt: createdAt,
      lastLogin: lastLogin,
    );
  }

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['user_id'] as String,
        phone: json['phone'] as String? ?? '',
        name: json['name'] as String? ?? '',
        email: json['email'] as String?,
        photoUrl: json['photo_url'] as String?,
        roleDefault: UserRole.fromValue(json['role_default'] as String? ?? 'member'),
        activeCommitteeId: json['active_committee_id'] as String?,
        isSuperUser: json['is_super_user'] as bool? ?? false,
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
        'created_at': createdAt?.toIso8601String(),
        'last_login': lastLogin?.toIso8601String(),
      };
}

DateTime? _parseDate(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
