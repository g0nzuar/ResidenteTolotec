import 'package:flutter/material.dart';

/// Franja de aviso de SOLO LECTURA. Se muestra cuando la cuenta del administrador
/// está inhabilitada (o su inmueble congelado): las consultas siguen, pero el
/// backend rechaza cualquier registro. El texto explica el porqué para no
/// sorprender con errores. Ver migr. 063/064.
class ReadOnlyBanner extends StatelessWidget {
  const ReadOnlyBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.amber.shade100,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.lock_outline, size: 20, color: Colors.amber.shade900),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(color: Colors.amber.shade900, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
