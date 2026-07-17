import '../models/enums.dart';

/// Vocabulario de UI derivado de [PropertyKind]: "renta" en inmuebles de
/// renta, "cuota de mantenimiento" en residenciales. Los identificadores de
/// código/BD (Member, tariffAmount, billing_frequency...) NUNCA cambian — solo
/// lo que ve el usuario. Ver CLAUDE.md > Glosario de dominio.
class CommitteeVocab {
  const CommitteeVocab._({
    required this.fee,
    required this.feeLower,
    required this.resident,
    required this.residentPlural,
  });

  /// "Renta" | "Cuota de mantenimiento" — para títulos y etiquetas.
  final String fee;

  /// "renta" | "cuota de mantenimiento" — para usar a media frase.
  final String feeLower;

  /// "Inquilino" | "Vecino" — para referirse al residente individual.
  final String resident;

  /// "inquilinos" | "vecinos" — plural en minúscula.
  final String residentPlural;

  factory CommitteeVocab.forKind(PropertyKind kind) => switch (kind) {
        PropertyKind.rental => const CommitteeVocab._(
            fee: 'Renta',
            feeLower: 'renta',
            resident: 'Inquilino',
            residentPlural: 'inquilinos',
          ),
        PropertyKind.residential => const CommitteeVocab._(
            fee: 'Cuota de mantenimiento',
            feeLower: 'cuota de mantenimiento',
            resident: 'Vecino',
            residentPlural: 'vecinos',
          ),
      };

  /// Vocabulario neutro (rentas) para pantallas sin un inmueble activo aún.
  static const rental = CommitteeVocab._(
    fee: 'Renta',
    feeLower: 'renta',
    resident: 'Inquilino',
    residentPlural: 'inquilinos',
  );
}
