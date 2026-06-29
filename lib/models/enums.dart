// Enumeraciones del dominio de AguaAdmin.
//
// Los `value` en snake_case coinciden con los ENUM de Postgres definidos en
// ANALISIS_ARQUITECTURA_MVP.md §3, para que el mapeo a/desde Supabase sea
// directo (sin tablas de traducción).
import 'package:flutter/material.dart';

/// Rol de un usuario dentro de un comité. Ver CLAUDE.md > Roles.
enum UserRole {
  admin('admin'), // Tesorero: dueño del comité, ve todo.
  vocal('vocal'), // Colector: registra pagos, ve avisos. No ve finanzas.
  member('member'); // Vecino: solo su cuenta.

  const UserRole(this.value);
  final String value;

  static UserRole fromValue(String value) =>
      UserRole.values.firstWhere((r) => r.value == value, orElse: () => UserRole.member);

  /// Etiqueta en español mexicano para mostrar en UI (lenguaje humano).
  String get label => switch (this) {
        UserRole.admin => 'Tesorero',
        UserRole.vocal => 'Vocal',
        UserRole.member => 'Vecino',
      };
}

/// Estado de revisión de la identidad (INE) de un usuario staff (tesorero/vocal).
/// Mapea al ENUM Postgres `identity_status`.
enum IdentityStatus {
  none('none'),
  pending('pending'),
  approved('approved'),
  rejected('rejected');

  const IdentityStatus(this.value);
  final String value;

  static IdentityStatus fromValue(String value) =>
      IdentityStatus.values.firstWhere((s) => s.value == value, orElse: () => IdentityStatus.none);

  String get label => switch (this) {
        IdentityStatus.none => 'Sin INE',
        IdentityStatus.pending => 'En revisión',
        IdentityStatus.approved => 'INE verificada',
        IdentityStatus.rejected => 'INE rechazada',
      };
}

/// Plan de suscripción del comité. Define el límite de tomas (`maxMembers`).
enum SubscriptionTier {
  free('free', 30),
  basic('basic', 150),
  standard('standard', 400),
  complete('complete', -1); // -1 = ilimitado

  const SubscriptionTier(this.value, this.maxMembers);
  final String value;
  final int maxMembers;

  bool get isUnlimited => maxMembers == -1;

  static SubscriptionTier fromValue(String value) =>
      SubscriptionTier.values.firstWhere((t) => t.value == value, orElse: () => SubscriptionTier.free);
}

/// Periodicidad de cobro de la tarifa.
enum BillingFrequency {
  monthly('monthly'),
  bimonthly('bimonthly'),
  quarterly('quarterly');

  const BillingFrequency(this.value);
  final String value;

  static BillingFrequency fromValue(String value) =>
      BillingFrequency.values.firstWhere((f) => f.value == value, orElse: () => BillingFrequency.monthly);

  String get label => switch (this) {
        BillingFrequency.monthly => 'Mensual',
        BillingFrequency.bimonthly => 'Bimestral',
        BillingFrequency.quarterly => 'Trimestral',
      };
}

/// Estado de un vecino respecto a sus pagos.
enum MemberStatus {
  active('active'),
  inactive('inactive'),
  delinquent('delinquent');

  const MemberStatus(this.value);
  final String value;

  static MemberStatus fromValue(String value) =>
      MemberStatus.values.firstWhere((s) => s.value == value, orElse: () => MemberStatus.active);
}

/// Categoría de gasto del comité (cloro, luz, etc.) para el reporte de asamblea.
enum ExpenseCategory {
  chlorine('chlorine'),
  electricity('electricity'),
  maintenance('maintenance'),
  labor('labor'),
  other('other');

  const ExpenseCategory(this.value);
  final String value;

  static ExpenseCategory fromValue(String value) =>
      ExpenseCategory.values.firstWhere((c) => c.value == value, orElse: () => ExpenseCategory.other);

  String get label => switch (this) {
        ExpenseCategory.chlorine => 'Cloro',
        ExpenseCategory.electricity => 'Electricidad',
        ExpenseCategory.maintenance => 'Mantenimiento',
        ExpenseCategory.labor => 'Fontanero / mano de obra',
        ExpenseCategory.other => 'Otro',
      };

  IconData get icon => switch (this) {
        ExpenseCategory.chlorine => Icons.science_outlined,
        ExpenseCategory.electricity => Icons.bolt_outlined,
        ExpenseCategory.maintenance => Icons.build_outlined,
        ExpenseCategory.labor => Icons.engineering_outlined,
        ExpenseCategory.other => Icons.receipt_long_outlined,
      };
}

/// Forma en que se recibió un pago. La app NO procesa el dinero (ver brief):
/// solo registra cómo lo cobró el tesorero.
enum PaymentMethod {
  cash('cash'),
  transfer('transfer'),
  check('check');

  const PaymentMethod(this.value);
  final String value;

  static PaymentMethod fromValue(String value) =>
      PaymentMethod.values.firstWhere((m) => m.value == value, orElse: () => PaymentMethod.cash);

  String get label => switch (this) {
        PaymentMethod.cash => 'Efectivo',
        PaymentMethod.transfer => 'Transferencia',
        PaymentMethod.check => 'Cheque',
      };
}
