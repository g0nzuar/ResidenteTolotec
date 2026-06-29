/// Comité visible en el descubrimiento del vecino (RPC `discover_committees`).
class DiscoverableCommittee {
  const DiscoverableCommittee({
    required this.id,
    required this.name,
    this.state,
    this.municipality,
    this.locality,
    this.isVerified = false,
    this.memberStatus = 'none',
  });

  final String id;
  final String name;
  final String? state;
  final String? municipality;
  final String? locality;
  final bool isVerified;

  /// 'member' (ya es del comité) | 'pending' (solicitud en revisión) | 'none'.
  final String memberStatus;

  bool get isMember => memberStatus == 'member';
  bool get isPending => memberStatus == 'pending';

  String get locationLabel => [
        if (locality != null && locality!.isNotEmpty) locality,
        if (municipality != null && municipality!.isNotEmpty) municipality,
        if (state != null && state!.isNotEmpty) state,
      ].join(', ');

  factory DiscoverableCommittee.fromJson(Map<String, dynamic> json) => DiscoverableCommittee(
        id: json['committee_id'] as String,
        name: (json['name'] as String?) ?? '',
        state: json['state'] as String?,
        municipality: json['municipality'] as String?,
        locality: json['locality'] as String?,
        isVerified: json['is_verified'] as bool? ?? false,
        memberStatus: (json['member_status'] as String?) ?? 'none',
      );
}

/// Solicitud de un vecino para unirse a un comité (la ve/decide el staff).
class JoinRequest {
  const JoinRequest({
    required this.id,
    required this.committeeId,
    required this.userId,
    this.requesterName,
    this.status = 'pending',
    this.createdAt,
  });

  final String id;
  final String committeeId;
  final String userId;
  final String? requesterName;
  final String status;
  final DateTime? createdAt;

  factory JoinRequest.fromJson(Map<String, dynamic> json) => JoinRequest(
        id: json['request_id'] as String,
        committeeId: json['committee_id'] as String,
        userId: json['user_id'] as String,
        requesterName: json['requester_name'] as String?,
        status: (json['status'] as String?) ?? 'pending',
        createdAt: json['created_at'] is String ? DateTime.tryParse(json['created_at'] as String) : null,
      );
}
