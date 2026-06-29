import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Procesado de la foto de perfil antes de subirla a Storage.
///
/// Para no gastar espacio en la base/almacenamiento, la foto se reduce al
/// tamaño estándar de foto de perfil (cuadrada de 512x512) y se vuelve a
/// codificar como JPEG ~85% (decenas de KB en vez de varios MB).
abstract class ImageUtil {
  static const int avatarSize = 512;
  static const int jpegQuality = 85;

  /// Recorta al centro en cuadrado, escala a [avatarSize] y devuelve JPEG.
  /// Si la imagen no se puede decodificar, devuelve los bytes originales.
  static Uint8List compressAvatar(Uint8List input) {
    final decoded = img.decodeImage(input);
    if (decoded == null) return input;

    // Recorte cuadrado centrado (lado = el menor de ancho/alto).
    final side = decoded.width < decoded.height ? decoded.width : decoded.height;
    final x = (decoded.width - side) ~/ 2;
    final y = (decoded.height - side) ~/ 2;
    final square = img.copyCrop(decoded, x: x, y: y, width: side, height: side);

    final resized = img.copyResize(square, width: avatarSize, height: avatarSize);
    return Uint8List.fromList(img.encodeJpg(resized, quality: jpegQuality));
  }

  static const int documentMaxWidth = 1280;

  /// Para documentos (INE): conserva la proporción, limita el ancho a
  /// [documentMaxWidth] y recodifica JPEG ~80%. La legibilidad importa, por eso
  /// no se recorta cuadrado.
  static Uint8List compressDocument(Uint8List input) {
    final decoded = img.decodeImage(input);
    if (decoded == null) return input;
    final resized = decoded.width > documentMaxWidth
        ? img.copyResize(decoded, width: documentMaxWidth)
        : decoded;
    return Uint8List.fromList(img.encodeJpg(resized, quality: 80));
  }
}
