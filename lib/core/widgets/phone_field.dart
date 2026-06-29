import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../validators.dart';

/// País con su lada telefónica, para el selector de prefijo.
class Country {
  const Country(this.flag, this.name, this.dialCode);
  final String flag;
  final String name;
  final String dialCode; // ej. '+52'

  String get label => '$flag $dialCode';
}

/// Lista corta de países comunes para los comités de México (México primero,
/// que es el predeterminado). Cubre EUA/Canadá, España y Latinoamérica.
const kCountries = <Country>[
  Country('🇲🇽', 'México', '+52'),
  Country('🇺🇸', 'EUA / Canadá', '+1'),
  Country('🇪🇸', 'España', '+34'),
  Country('🇬🇹', 'Guatemala', '+502'),
  Country('🇧🇿', 'Belice', '+501'),
  Country('🇸🇻', 'El Salvador', '+503'),
  Country('🇭🇳', 'Honduras', '+504'),
  Country('🇳🇮', 'Nicaragua', '+505'),
  Country('🇨🇷', 'Costa Rica', '+506'),
  Country('🇵🇦', 'Panamá', '+507'),
  Country('🇨🇴', 'Colombia', '+57'),
  Country('🇻🇪', 'Venezuela', '+58'),
  Country('🇪🇨', 'Ecuador', '+593'),
  Country('🇵🇪', 'Perú', '+51'),
  Country('🇨🇱', 'Chile', '+56'),
  Country('🇦🇷', 'Argentina', '+54'),
  Country('🇧🇴', 'Bolivia', '+591'),
  Country('🇺🇾', 'Uruguay', '+598'),
  Country('🇵🇾', 'Paraguay', '+595'),
  Country('🇧🇷', 'Brasil', '+55'),
];

const kDefaultDialCode = '+52';

/// Une lada de país + número nacional en un número internacional de solo
/// dígitos, listo para guardar o para wa.me (ej. '+52' + '7225211951' →
/// '527225211951').
String composeInternationalPhone(String dialCode, String localNumber) {
  return Validators.digits(dialCode) + Validators.digits(localNumber);
}

/// Separa un número internacional guardado (solo dígitos) en (lada, número
/// nacional de 10 dígitos) para precargar el campo al editar. Si no reconoce la
/// lada, asume México.
({String dialCode, String localNumber}) splitInternationalPhone(String? stored) {
  final d = Validators.digits(stored ?? '');
  if (d.length <= 10) return (dialCode: kDefaultDialCode, localNumber: d);
  final local = d.substring(d.length - 10);
  final prefix = d.substring(0, d.length - 10);
  final match = kCountries.where((c) => Validators.digits(c.dialCode) == prefix).firstOrNull;
  return (dialCode: match?.dialCode ?? kDefaultDialCode, localNumber: local);
}

/// Campo de teléfono con selector de lada de país a la izquierda
/// (`[+52] [7225211951]`). México es el predeterminado. El campo de número
/// acepta solo dígitos (máximo 10).
///
/// El [controller] guarda el número NACIONAL (10 dígitos). La lada se controla
/// con [dialCode] + [onDialCodeChanged] (el padre la conserva). Para obtener el
/// número internacional usa [composeInternationalPhone].
class PhoneField extends StatelessWidget {
  const PhoneField({
    super.key,
    required this.controller,
    required this.dialCode,
    required this.onDialCodeChanged,
    this.hintText = '10 dígitos',
    this.enabled = true,
  });

  final TextEditingController controller;
  final String dialCode;
  final ValueChanged<String> onDialCodeChanged;
  final String hintText;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Selector de lada de país.
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).colorScheme.outline),
            borderRadius: BorderRadius.circular(4),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: dialCode,
              isDense: true,
              onChanged: enabled ? (v) => onDialCodeChanged(v ?? kDefaultDialCode) : null,
              items: [
                for (final c in kCountries)
                  DropdownMenuItem(
                    value: c.dialCode,
                    child: Text('${c.flag} ${c.dialCode}', style: const TextStyle(fontSize: 16)),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            decoration: InputDecoration(hintText: hintText),
          ),
        ),
      ],
    );
  }
}
