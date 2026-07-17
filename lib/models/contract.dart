/// Imagen del contrato firmado de un residente. Tabla `contracts` (migración 053).
///
/// NO es firma electrónica: el administrador sube 1+ imágenes por residente a un
/// bucket PRIVADO (`contracts`, carpeta = `member_id`), y el residente dueño puede
/// consultarlas. `storagePath` es la ruta del objeto en Storage; la URL firmada se
/// pide aparte (`ContractRepository.signedUrl`).
class Contract {
  const Contract({
    required this.id,
    required this.committeeId,
    required this.memberId,
    required this.storagePath,
    this.uploadedById,
    this.createdAt,
  });

  final String id;
  final String committeeId;
  final String memberId;
  final String storagePath;
  final String? uploadedById;
  final DateTime? createdAt;

  factory Contract.fromJson(Map<String, dynamic> json) => Contract(
        id: json['contract_id'] as String,
        committeeId: json['committee_id'] as String,
        memberId: json['member_id'] as String,
        storagePath: json['storage_path'] as String,
        uploadedById: json['uploaded_by_id'] as String?,
        createdAt: json['created_at'] is String ? DateTime.tryParse(json['created_at'] as String) : null,
      );

  Map<String, dynamic> toJson() => {
        'contract_id': id,
        'committee_id': committeeId,
        'member_id': memberId,
        'storage_path': storagePath,
        'uploaded_by_id': uploadedById,
        'created_at': createdAt?.toUtc().toIso8601String(),
      };
}
