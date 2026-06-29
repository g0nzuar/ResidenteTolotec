import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

/// Compartir contenido por WhatsApp (y otras apps) como ARCHIVO con leyenda.
///
/// Decisión de producto: todo lo que se envía por WhatsApp va como imagen o PDF,
/// no como texto suelto. Los recibos/fichas/anomalías se mandan como IMAGEN
/// (se previsualizan dentro del chat, ideal para adultos mayores); los reportes
/// de asamblea como PDF (varias páginas). El texto que se pase como [caption]
/// viaja como pie/leyenda del archivo.
///
/// En Android la hoja de compartir nativa no permite preseleccionar un contacto
/// y adjuntar archivo a la vez; el usuario elige el contacto al compartir.
abstract class ShareService {
  /// Convierte la primera página de un PDF en PNG para compartirla como imagen.
  ///
  /// El PDF rasterizado tiene fondo TRANSPARENTE; al compartirse, WhatsApp lo
  /// muestra sobre negro y el texto (oscuro) se vuelve ilegible. Por eso se
  /// aplana sobre un fondo BLANCO antes de devolverlo.
  static Future<Uint8List> pdfToPng(Uint8List pdfBytes, {double dpi = 200}) async {
    await for (final page in Printing.raster(pdfBytes, dpi: dpi)) {
      final raw = await page.toPng();
      return _flattenOnWhite(raw);
    }
    throw StateError('No se pudo generar la imagen');
  }

  /// Compone la imagen (con transparencia) sobre un fondo blanco opaco.
  static Uint8List _flattenOnWhite(Uint8List pngBytes) {
    final src = img.decodePng(pngBytes);
    if (src == null) return pngBytes;
    final bg = img.Image(width: src.width, height: src.height);
    img.fill(bg, color: img.ColorRgb8(255, 255, 255));
    img.compositeImage(bg, src);
    return Uint8List.fromList(img.encodePng(bg));
  }

  /// Comparte una imagen PNG (con leyenda opcional).
  static Future<void> shareImage(
    Uint8List pngBytes, {
    required String filename,
    String? caption,
  }) =>
      _shareBytes(pngBytes, filename: _withExt(filename, 'png'), mime: 'image/png', caption: caption);

  /// Comparte un PDF (con leyenda opcional).
  static Future<void> sharePdf(
    Uint8List pdfBytes, {
    required String filename,
    String? caption,
  }) =>
      _shareBytes(pdfBytes, filename: _withExt(filename, 'pdf'), mime: 'application/pdf', caption: caption);

  /// Atajo: construye el PDF, lo rasteriza a PNG y lo comparte como imagen.
  static Future<void> sharePdfAsImage(
    Uint8List pdfBytes, {
    required String filename,
    String? caption,
  }) async {
    final png = await pdfToPng(pdfBytes);
    await shareImage(png, filename: filename, caption: caption);
  }

  static Future<void> _shareBytes(
    Uint8List bytes, {
    required String filename,
    required String mime,
    String? caption,
  }) async {
    final dir = await getTemporaryDirectory();
    final safeName = filename.replaceAll(RegExp(r'[^\w\-. ]'), '_');
    final file = File('${dir.path}/$safeName');
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: mime, name: safeName)],
      text: caption,
    );
  }

  static String _withExt(String name, String ext) =>
      name.toLowerCase().endsWith('.$ext') ? name : '$name.$ext';
}
