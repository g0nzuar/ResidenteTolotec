import 'package:uuid/uuid.dart';

/// Generador de identificadores únicos para entidades nuevas.
///
/// Usamos UUID v4 generados en el cliente (no autoincrement del servidor) por
/// dos razones:
///  1. Las llaves primarias en Supabase son `uuid`; un id como "c-123" no es
///     válido y la inserción fallaría.
///  2. Es la base correcta para offline-first: el id es estable desde que se
///     crea el registro sin conexión hasta que se sincroniza, sin colisiones.
String newId() => const Uuid().v4();
