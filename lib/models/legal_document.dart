/// Texto legal editable por el super usuario (Términos, Privacidad, Contrato).
/// Tabla `legal_documents`. Se muestran en el registro para que el usuario los
/// acepte (3 checks).
class LegalDocument {
  const LegalDocument({
    required this.docType,
    required this.title,
    required this.content,
    this.version = 1,
  });

  /// 'terms' | 'privacy' | 'contract'.
  final String docType;
  final String title;
  final String content;
  final int version;

  /// Etiqueta corta para el check del registro.
  String get shortLabel => switch (docType) {
        'terms' => 'los Términos de servicio',
        'privacy' => 'la Política de privacidad',
        'contract' => 'el Deslinde de responsabilidad',
        _ => title,
      };

  LegalDocument copyWith({String? title, String? content, int? version}) => LegalDocument(
        docType: docType,
        title: title ?? this.title,
        content: content ?? this.content,
        version: version ?? this.version,
      );

  factory LegalDocument.fromJson(Map<String, dynamic> json) => LegalDocument(
        docType: json['doc_type'] as String,
        title: (json['title'] as String?) ?? '',
        content: (json['content'] as String?) ?? '',
        version: (json['version'] as num?)?.toInt() ?? 1,
      );

  Map<String, dynamic> toJson() => {
        'doc_type': docType,
        'title': title,
        'content': content,
        'version': version,
      };
}
