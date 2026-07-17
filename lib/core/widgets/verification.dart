import 'package:flutter/material.dart';

import '../app_info.dart';

/// Piezas visuales reutilizables de verificación (anti-fraude): badges de
/// "verificado" y la leyenda roja de "no verificado".

/// Badge verde con palomita (ej. "Comité verificado", "INE verificada").
class VerifiedChip extends StatelessWidget {
  const VerifiedChip({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.green.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified, size: 16, color: Colors.green.shade700),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ),
    );
  }
}

/// Chip neutro (gris) cuando algo aún no está verificado.
class PendingChip extends StatelessWidget {
  const PendingChip({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade400),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.hourglass_empty, size: 15, color: Colors.grey.shade600),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ),
    );
  }
}

/// Texto de la leyenda de inmueble no verificado (vista del propio inmueble).
const kUnverifiedCommitteeText =
    'Inmueble aún no verificado por ${AppInfo.name}. Confirma con tu administrador '
    'antes de entregar cualquier monto o información.';

/// Texto de la leyenda cuando un residente ve el perfil de un miembro del staff.
const kUnverifiedMemberText =
    'El inmueble al que pertenece esta persona aún no es verificado por ${AppInfo.name}. '
    'Confirma antes de pagar.';

/// Tarjeta roja de advertencia "no verificado". Pásale el texto correspondiente.
class UnverifiedBanner extends StatelessWidget {
  const UnverifiedBanner({super.key, this.text = kUnverifiedCommitteeText});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade300),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.red.shade700),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: TextStyle(color: Colors.red.shade900, fontWeight: FontWeight.w600, height: 1.3)),
          ),
        ],
      ),
    );
  }
}
