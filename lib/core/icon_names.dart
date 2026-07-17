import 'package:flutter/material.dart';

/// Mapa cerrado nombre→ícono para las categorías de gasto (`expense_categories.icon`).
/// Dart no permite resolver un `IconData` por nombre en tiempo de ejecución, así
/// que el catálogo solo ofrece esta lista fija al editar (ver `catalogs_screen.dart`).
const Map<String, IconData> kExpenseCategoryIcons = {
  'science_outlined': Icons.science_outlined,
  'bolt_outlined': Icons.bolt_outlined,
  'build_outlined': Icons.build_outlined,
  'engineering_outlined': Icons.engineering_outlined,
  'receipt_long_outlined': Icons.receipt_long_outlined,
  'water_drop_outlined': Icons.water_drop_outlined,
  'cleaning_services_outlined': Icons.cleaning_services_outlined,
  'security_outlined': Icons.security_outlined,
  'local_shipping_outlined': Icons.local_shipping_outlined,
  'more_horiz': Icons.more_horiz,
};

/// Ícono de una categoría de gasto por su `code` de nombre (con fallback).
IconData iconForExpenseCategory(String? name) => kExpenseCategoryIcons[name] ?? Icons.receipt_long_outlined;
