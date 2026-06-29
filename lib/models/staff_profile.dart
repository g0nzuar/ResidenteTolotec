import 'enums.dart';

/// Datos PÚBLICOS de un miembro del staff (tesorero/vocal) que un vecino puede
/// ver de su comité: nombre, foto, teléfono, rol y si su INE está verificada.
/// Viene de la función `committee_staff` (no expone correo ni la INE).
class StaffProfile {
  const StaffProfile({
    required this.userId,
    required this.name,
    this.photoUrl,
    this.phone,
    this.role = UserRole.vocal,
    this.ineApproved = false,
  });

  final String userId;
  final String name;
  final String? photoUrl;
  final String? phone;
  final UserRole role;
  final bool ineApproved;

  factory StaffProfile.fromJson(Map<String, dynamic> json) => StaffProfile(
        userId: json['user_id'] as String,
        name: (json['name'] as String?) ?? '',
        photoUrl: json['photo_url'] as String?,
        phone: json['phone'] as String?,
        role: UserRole.fromValue((json['role'] as String?) ?? 'vocal'),
        ineApproved: json['ine_approved'] as bool? ?? false,
      );
}
