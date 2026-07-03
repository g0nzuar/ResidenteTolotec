import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../app_info.dart';
import '../../models/anomaly_report.dart';
import '../../models/app_notification.dart';
import '../../models/expense.dart';
import '../../models/meeting.dart';
import '../../models/member.dart';
import '../../models/my_data_export.dart';
import '../../models/receipt.dart';

/// Genera y comparte/imprime PDFs (recibos y reportes).
///
/// El recibo es marketing: cada PDF lleva la leyenda de [AppInfo.receiptFooter]
/// al pie. La generación no depende de red ni de Supabase (funciona offline).
abstract class PdfService {
  // Color primario azul marino / verde agua del producto (0xFF0F766E).
  static const _primary = PdfColor.fromInt(0xFF0F766E);
  static const _softGrey = PdfColor.fromInt(0xFF6B7280);

  // Tema de fuentes Plus Jakarta Sans (soporta acentos del español y U+2014).
  // Se carga de los assets una sola vez y se reutiliza.
  static pw.ThemeData? _cachedTheme;
  static Future<pw.ThemeData> _theme() async {
    if (_cachedTheme != null) return _cachedTheme!;
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/PlusJakartaSans-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/PlusJakartaSans-Bold.ttf'));
    return _cachedTheme = pw.ThemeData.withFont(base: regular, bold: bold);
  }

  /// Construye el PDF de un recibo de pago.
  static Future<Uint8List> buildReceipt({
    required Receipt receipt,
    required Member member,
    required double amount,
    required String committeeName,
    required String adminName,
    String? period,
    bool committeeVerified = true,
  }) async {
    final doc = pw.Document(theme: await _theme());
    final fecha = receipt.generatedAt ?? DateTime.now();
    final periodo = period ?? receipt.description ?? 'Cuota de agua';

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        build: (context) => pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(12),
          ),
          padding: const pw.EdgeInsets.all(24),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(height: 6, color: _primary),
              pw.SizedBox(height: 16),
              pw.Center(
                child: pw.Column(
                  children: [
                    pw.Text(AppInfo.name,
                        style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: _primary)),
                    pw.Text('RECIBO DE PAGO',
                        style: const pw.TextStyle(fontSize: 11, color: _softGrey, letterSpacing: 1.5)),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
              if (!committeeVerified) ...[
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.red50,
                    border: pw.Border.all(color: PdfColors.red300),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Text(
                    'Comité aún no verificado por El Agua. Confirma con tu comité de '
                    'agua local antes de entregar cualquier monto o información.',
                    style: pw.TextStyle(fontSize: 10, color: PdfColors.red900, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                pw.SizedBox(height: 12),
              ],
              _row('Comité', committeeName),
              pw.Divider(color: PdfColors.grey300),
              _row('Vecino', member.name),
              _row('Toma', '#${member.serviceNumber}'),
              pw.Divider(color: PdfColors.grey300),
              _row('Periodo', periodo),
              _row('Monto', '\$${amount.toStringAsFixed(2)}', emphasize: true),
              _row('Fecha y hora',
                  '${fecha.day}/${fecha.month}/${fecha.year}, ${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}'),
              _row('Expedido por', receipt.issuedByLabel ?? adminName),
              // Referencia corta y legible (el id real es un UUID largo).
              _row('Referencia', '#${_shortRef(receipt.id)}'),
              if (receipt.details != null && receipt.details!.isNotEmpty) ...[
                pw.SizedBox(height: 8),
                pw.Text(receipt.details!, style: const pw.TextStyle(fontSize: 11, color: _softGrey)),
              ],
              pw.Spacer(),
              pw.Divider(color: PdfColors.grey300),
              pw.Center(
                child: pw.Text(AppInfo.receiptFooter,
                    style: const pw.TextStyle(fontSize: 10, color: _softGrey)),
              ),
            ],
          ),
        ),
      ),
    );
    return doc.save();
  }

  /// Construye el PDF del reporte para la asamblea.
  static Future<Uint8List> buildReport({
    required String committeeName,
    required String periodLabel,
    required double ingresos,
    required double gastos,
    required int morosos,
    required int totalVecinos,
    required List<Expense> expenses,
  }) async {
    final doc = pw.Document(theme: await _theme());
    final saldo = ingresos - gastos;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Text(AppInfo.name,
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _primary)),
          pw.Text('Reporte para la asamblea',
              style: const pw.TextStyle(fontSize: 14, color: _softGrey)),
          pw.SizedBox(height: 4),
          pw.Text('$committeeName · $periodLabel'),
          pw.SizedBox(height: 20),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(color: _primary, borderRadius: pw.BorderRadius.circular(8)),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Saldo disponible', style: const pw.TextStyle(color: PdfColors.white, fontSize: 12)),
                pw.Text('\$${saldo.toStringAsFixed(2)}',
                    style: pw.TextStyle(color: PdfColors.white, fontSize: 26, fontWeight: pw.FontWeight.bold)),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          _row('Ingresos (pagos)', '\$${ingresos.toStringAsFixed(2)}'),
          _row('Gastos del comité', '- \$${gastos.toStringAsFixed(2)}'),
          _row('Vecinos morosos', '$morosos de $totalVecinos'),
          pw.SizedBox(height: 20),
          pw.Text('Detalle de gastos', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          if (expenses.isEmpty)
            pw.Text('Sin gastos registrados.', style: const pw.TextStyle(color: _softGrey))
          else
            pw.TableHelper.fromTextArray(
              headers: ['Fecha', 'Categoría', 'Descripción', 'Monto'],
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: _primary),
              cellAlignment: pw.Alignment.centerLeft,
              cellStyle: const pw.TextStyle(fontSize: 10),
              data: [
                for (final e in expenses)
                  [
                    '${e.expenseDate.day}/${e.expenseDate.month}/${e.expenseDate.year}',
                    e.category.label,
                    e.description,
                    '\$${e.amount.toStringAsFixed(2)}',
                  ],
              ],
            ),
          pw.SizedBox(height: 24),
          pw.Divider(color: PdfColors.grey300),
          pw.Center(
            child: pw.Text(AppInfo.receiptFooter,
                style: const pw.TextStyle(fontSize: 10, color: _softGrey)),
          ),
        ],
      ),
    );
    return doc.save();
  }

  /// Ficha de acceso del vecino a la app, para compartir por WhatsApp.
  static Future<Uint8List> buildAccountCard({
    required String name,
    required String committeeName,
    required String email,
    String? tempPassword,
    String? phone,
  }) async {
    final doc = pw.Document(theme: await _theme());
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        build: (context) => pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(12),
          ),
          padding: const pw.EdgeInsets.all(24),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(height: 6, color: _primary),
              pw.SizedBox(height: 16),
              pw.Center(
                child: pw.Column(children: [
                  pw.Text(AppInfo.name,
                      style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: _primary)),
                  pw.Text('FICHA DE ACCESO',
                      style: const pw.TextStyle(fontSize: 11, color: _softGrey, letterSpacing: 1.5)),
                ]),
              ),
              pw.SizedBox(height: 24),
              _row('Vecino', name),
              _row('Comité', committeeName),
              pw.Divider(color: PdfColors.grey300),
              _row('Correo (usuario)', email),
              if (tempPassword != null) _row('Contraseña temporal', tempPassword, emphasize: true),
              if (phone != null && phone.isNotEmpty) _row('Teléfono', phone),
              pw.SizedBox(height: 12),
              pw.Text(
                tempPassword != null
                    ? 'Entra a la app ${AppInfo.name} con tu correo y esta contraseña temporal. '
                        'Al entrar, cámbiala en Perfil > Seguridad. También te enviamos un correo.'
                    : 'Descarga la app ${AppInfo.name} y regístrate con tu correo para ver tus pagos y avisos.',
                style: const pw.TextStyle(fontSize: 11, color: _softGrey),
              ),
              pw.Spacer(),
              pw.Divider(color: PdfColors.grey300),
              pw.Center(
                child: pw.Text('${AppInfo.name} — ${AppInfo.domain}',
                    style: const pw.TextStyle(fontSize: 10, color: _softGrey)),
              ),
            ],
          ),
        ),
      ),
    );
    return doc.save();
  }

  /// Detalle de un reporte de anomalía, para que el staff lo mande por WhatsApp
  /// al atenderlo (junto con el saludo "Le escribo con respecto al reporte ...").
  static Future<Uint8List> buildAnomalyReport({
    required AnomalyReport anomaly,
    required String committeeName,
  }) async {
    final doc = pw.Document(theme: await _theme());
    final fecha = anomaly.createdAt ?? DateTime.now();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        build: (context) => pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(12),
          ),
          padding: const pw.EdgeInsets.all(24),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(height: 6, color: _primary),
              pw.SizedBox(height: 16),
              pw.Center(
                child: pw.Column(children: [
                  pw.Text(AppInfo.name,
                      style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: _primary)),
                  pw.Text('REPORTE DE ANOMALÍA',
                      style: const pw.TextStyle(fontSize: 11, color: _softGrey, letterSpacing: 1.5)),
                ]),
              ),
              pw.SizedBox(height: 24),
              _row('Reporte', '#${_shortRef(anomaly.id)}'),
              _row('Comité', committeeName),
              pw.Divider(color: PdfColors.grey300),
              _row('Tipo de falla', anomaly.failureType, emphasize: true),
              _row('Reporta', anomaly.reporterName),
              _row('Dirección', anomaly.address),
              if (anomaly.reporterPhone != null && anomaly.reporterPhone!.isNotEmpty)
                _row('Celular', anomaly.reporterPhone!),
              _row('Fecha',
                  '${fecha.day}/${fecha.month}/${fecha.year}, ${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}'),
              if (anomaly.details != null && anomaly.details!.isNotEmpty) ...[
                pw.SizedBox(height: 8),
                pw.Text('Detalles:', style: const pw.TextStyle(color: _softGrey, fontSize: 12)),
                pw.Text(anomaly.details!, style: const pw.TextStyle(fontSize: 12)),
              ],
              pw.Spacer(),
              pw.Divider(color: PdfColors.grey300),
              pw.Center(
                child: pw.Text(AppInfo.receiptFooter,
                    style: const pw.TextStyle(fontSize: 10, color: _softGrey)),
              ),
            ],
          ),
        ),
      ),
    );
    return doc.save();
  }

  /// Reporte de quién vio un aviso (para el tesorero/vocal): lista de vecinos con
  /// cuenta y si ya lo marcaron como visto. Se descarga/comparte como PDF.
  static Future<Uint8List> buildAnnouncementReads({
    required String announcementTitle,
    required String committeeName,
    required List<NotificationReceipt> reads,
  }) async {
    final doc = pw.Document(theme: await _theme());
    final vistos = reads.where((r) => r.isRead).length;
    String fecha(DateTime? d) => d == null
        ? '—'
        : '${d.day}/${d.month}/${d.year}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Text(AppInfo.name,
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _primary)),
          pw.Text('Quién vio el aviso', style: const pw.TextStyle(fontSize: 14, color: _softGrey)),
          pw.SizedBox(height: 4),
          pw.Text('$committeeName · $announcementTitle'),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(color: _primary, borderRadius: pw.BorderRadius.circular(8)),
            child: pw.Text('$vistos de ${reads.length} ya lo vieron',
                style: pw.TextStyle(color: PdfColors.white, fontSize: 16, fontWeight: pw.FontWeight.bold)),
          ),
          pw.SizedBox(height: 16),
          if (reads.isEmpty)
            pw.Text('Aún no hay vecinos con cuenta para este aviso.', style: const pw.TextStyle(color: _softGrey))
          else
            pw.TableHelper.fromTextArray(
              headers: ['Vecino', 'Estado', 'Fecha'],
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: _primary),
              cellAlignment: pw.Alignment.centerLeft,
              cellStyle: const pw.TextStyle(fontSize: 10),
              data: [
                for (final r in reads) [r.name, r.isRead ? 'Visto' : 'Sin ver', fecha(r.readAt)],
              ],
            ),
          pw.SizedBox(height: 24),
          pw.Divider(color: PdfColors.grey300),
          pw.Center(
            child: pw.Text(AppInfo.receiptFooter, style: const pw.TextStyle(fontSize: 10, color: _softGrey)),
          ),
        ],
      ),
    );
    return doc.save();
  }

  /// Reporte de asistencia a una reunión (para el staff): lista de vecinos que
  /// asistieron, con el motivo, lugar y fecha de la reunión.
  static Future<Uint8List> buildMeetingAttendance({
    required String committeeName,
    required Meeting meeting,
    required List<String> attendeeNames,
    required int totalMembers,
  }) async {
    final doc = pw.Document(theme: await _theme());
    final d = meeting.scheduledAt;
    final fecha =
        '${d.day}/${d.month}/${d.year}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Text(AppInfo.name,
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _primary)),
          pw.Text('Reporte de asistencia', style: const pw.TextStyle(fontSize: 14, color: _softGrey)),
          pw.SizedBox(height: 4),
          pw.Text(committeeName),
          pw.SizedBox(height: 12),
          _row('Motivo', meeting.reason, emphasize: true),
          _row('Lugar', meeting.place),
          _row('Fecha y hora', fecha),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(color: _primary, borderRadius: pw.BorderRadius.circular(8)),
            child: pw.Text('${attendeeNames.length} de $totalMembers asistieron',
                style: pw.TextStyle(color: PdfColors.white, fontSize: 16, fontWeight: pw.FontWeight.bold)),
          ),
          pw.SizedBox(height: 16),
          if (attendeeNames.isEmpty)
            pw.Text('No se registró asistencia.', style: const pw.TextStyle(color: _softGrey))
          else
            pw.TableHelper.fromTextArray(
              headers: ['#', 'Vecino que asistió'],
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: _primary),
              cellAlignment: pw.Alignment.centerLeft,
              cellStyle: const pw.TextStyle(fontSize: 10),
              data: [
                for (var i = 0; i < attendeeNames.length; i++) ['${i + 1}', attendeeNames[i]],
              ],
            ),
          pw.SizedBox(height: 24),
          pw.Divider(color: PdfColors.grey300),
          pw.Center(
            child: pw.Text(AppInfo.receiptFooter, style: const pw.TextStyle(fontSize: 10, color: _softGrey)),
          ),
        ],
      ),
    );
    return doc.save();
  }

  /// Abre el diálogo nativo de compartir/guardar para un PDF.
  static Future<void> share(Uint8List bytes, {required String filename}) =>
      Printing.sharePdf(bytes: bytes, filename: filename);

  /// Referencia corta y legible del id (para mostrar números de reporte/recibo).
  static String shortRef(String id) => _shortRef(id);

  /// Abre la vista de impresión del sistema.
  static Future<void> printDoc(Uint8List bytes) =>
      Printing.layoutPdf(onLayout: (_) async => bytes);

  /// PDF con los **datos personales del titular** (derecho de acceso ARCO).
  /// Incluye perfil, membresías del padrón, pagos, recibos y consentimientos.
  static Future<Uint8List> buildDataExport(MyDataExport data) async {
    final doc = pw.Document(theme: await _theme());
    String d(DateTime? x) => x == null ? '—' : '${x.day}/${x.month}/${x.year}';
    const methodLabel = {'cash': 'Efectivo', 'transfer': 'Transferencia', 'check': 'Cheque'};
    const statusLabel = {'active': 'Activo', 'inactive': 'Inactivo', 'delinquent': 'Moroso'};
    const docLabel = {'terms': 'Términos', 'privacy': 'Privacidad', 'contract': 'Deslinde'};
    final p = data.profile;

    pw.Widget section(String title) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 20, bottom: 8),
          child: pw.Text(title, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        );
    pw.Widget table(List<String> headers, List<List<String>> rows, String emptyMsg) => rows.isEmpty
        ? pw.Text(emptyMsg, style: const pw.TextStyle(color: _softGrey))
        : pw.TableHelper.fromTextArray(
            headers: headers,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: _primary),
            cellAlignment: pw.Alignment.centerLeft,
            cellStyle: const pw.TextStyle(fontSize: 10),
            data: rows,
          );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Text(AppInfo.name,
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _primary)),
          pw.Text('Mis datos personales',
              style: const pw.TextStyle(fontSize: 14, color: _softGrey)),
          pw.SizedBox(height: 4),
          pw.Text('Generado el ${d(data.generatedAt)}'),
          section('Datos de la cuenta'),
          _row('Nombre', p.name),
          if (p.email != null && p.email!.isNotEmpty) _row('Correo', p.email!),
          if (p.phone.isNotEmpty) _row('Teléfono', p.phone),
          _row('Rol', p.isSuperUser ? 'Super usuario' : p.roleDefault.label),
          section('Mis fichas en el padrón'),
          table(
            ['Comité', 'Dirección', 'Estado'],
            [for (final m in data.memberships) [m.committeeName, m.address, statusLabel[m.status] ?? m.status]],
            'Sin fichas en ningún comité.',
          ),
          section('Mis pagos'),
          table(
            ['Comité', 'Fecha', 'Periodo', 'Monto', 'Método', 'Estado'],
            [
              for (final x in data.payments)
                [
                  x.committeeName,
                  d(x.date),
                  x.monthCovered,
                  '\$${x.amount.toStringAsFixed(2)}',
                  methodLabel[x.method] ?? x.method,
                  x.cancelled ? 'Anulado' : 'Válido',
                ],
            ],
            'Sin pagos registrados.',
          ),
          section('Mis recibos'),
          table(
            ['Comité', 'Fecha', 'Descripción', 'Acuse'],
            [
              for (final r in data.receipts)
                [r.committeeName, d(r.date), r.description, r.acknowledged ? 'Sí' : 'No'],
            ],
            'Sin recibos.',
          ),
          section('Consentimientos aceptados'),
          table(
            ['Documento', 'Versión', 'Fecha'],
            [for (final c in data.consents) [docLabel[c.docType] ?? c.docType, 'v${c.version}', d(c.acceptedAt)]],
            'Sin consentimientos registrados.',
          ),
          pw.SizedBox(height: 24),
          pw.Divider(color: PdfColors.grey300),
          pw.Center(
            child: pw.Text(AppInfo.receiptFooter,
                style: const pw.TextStyle(fontSize: 10, color: _softGrey)),
          ),
        ],
      ),
    );
    return doc.save();
  }

  /// Referencia corta y legible a partir del id (UUID largo o id mock corto).
  static String _shortRef(String id) {
    final clean = id.replaceAll('-', '');
    return (clean.length <= 8 ? clean : clean.substring(0, 8)).toUpperCase();
  }

  static pw.Widget _row(String label, String value, {bool emphasize = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label, style: const pw.TextStyle(color: _softGrey, fontSize: 12)),
            pw.SizedBox(width: 12),
            // Expanded + alineación derecha: el valor (ej. nombres largos) se
            // ajusta y nunca se sale del margen del recibo.
            pw.Expanded(
              child: pw.Text(
                value,
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                  fontSize: emphasize ? 16 : 12,
                  fontWeight: pw.FontWeight.bold,
                  color: emphasize ? _primary : PdfColors.black,
                ),
              ),
            ),
          ],
        ),
      );
}
