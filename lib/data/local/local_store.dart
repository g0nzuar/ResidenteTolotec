import 'dart:convert';

import 'package:hive/hive.dart';

/// Almacén clave→valor (cadenas) que respalda la caché offline y la cola de
/// sincronización. Se abstrae para poder usar Hive en runtime y un mapa en
/// memoria en las pruebas (sin tocar disco).
abstract interface class KeyValueStore {
  String? read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  List<String> keys();
}

/// Implementación en memoria (pruebas).
class MapKeyValueStore implements KeyValueStore {
  final Map<String, String> _data = {};
  @override
  String? read(String key) => _data[key];
  @override
  Future<void> write(String key, String value) async => _data[key] = value;
  @override
  Future<void> delete(String key) async => _data.remove(key);
  @override
  List<String> keys() => _data.keys.toList();
}

/// Implementación con Hive (runtime).
class HiveKeyValueStore implements KeyValueStore {
  HiveKeyValueStore(this._box);
  final Box<String> _box;
  @override
  String? read(String key) => _box.get(key);
  @override
  Future<void> write(String key, String value) => _box.put(key, value);
  @override
  Future<void> delete(String key) => _box.delete(key);
  @override
  List<String> keys() => _box.keys.cast<String>().toList();
}

/// Caché de listas/objetos JSON de entidades, por clave de consulta
/// (ej. `payments:byCommittee:<id>`). Lo que se guardó online se sirve offline.
class OfflineCache {
  OfflineCache(this._kv);
  final KeyValueStore _kv;

  /// Todas las claves cacheadas (para parchear listas relacionadas).
  List<String> get keys => _kv.keys();

  List<Map<String, dynamic>> readList(String key) {
    final raw = _kv.read(key);
    if (raw == null) return const [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.cast<Map<String, dynamic>>();
  }

  Future<void> writeList(String key, List<Map<String, dynamic>> rows) =>
      _kv.write(key, jsonEncode(rows));

  Map<String, dynamic>? readOne(String key) {
    final raw = _kv.read(key);
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> writeOne(String key, Map<String, dynamic> row) => _kv.write(key, jsonEncode(row));

  /// Inserta/actualiza un elemento (por su `idField`) en una lista cacheada,
  /// para reflejar una escritura optimista hecha sin conexión.
  Future<void> upsertInList(String key, Map<String, dynamic> row, String idField) async {
    final list = readList(key).toList();
    final i = list.indexWhere((e) => e[idField] == row[idField]);
    if (i == -1) {
      list.add(row);
    } else {
      list[i] = row;
    }
    await writeList(key, list);
  }
}

/// Una operación de escritura pendiente de sincronizar con el servidor.
class SyncOp {
  SyncOp({required this.id, required this.type, required this.payload, required this.createdAt});

  /// Id propio de la operación en la cola (no el de la entidad).
  final String id;

  /// Tipo, ej. `payments.register`, `committee_members.update`. Lo despacha el SyncRunner.
  final String type;
  final Map<String, dynamic> payload;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'payload': payload,
        'created_at': createdAt.toIso8601String(),
      };

  factory SyncOp.fromJson(Map<String, dynamic> json) => SyncOp(
        id: json['id'] as String,
        type: json['type'] as String,
        payload: (json['payload'] as Map).cast<String, dynamic>(),
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

/// Cola FIFO de operaciones pendientes. Cada op se guarda bajo `op:<seq>` para
/// preservar el orden de captura (clave a [SyncRunner] para reproducirlas bien).
class SyncQueue {
  SyncQueue(this._kv);
  final KeyValueStore _kv;
  static const _prefix = 'op:';

  Future<void> add(SyncOp op) => _kv.write('$_prefix${op.id}', jsonEncode(op.toJson()));

  Future<void> remove(String opId) => _kv.delete('$_prefix$opId');

  /// Operaciones pendientes en orden de captura (por `created_at`).
  List<SyncOp> all() {
    final ops = _kv
        .keys()
        .where((k) => k.startsWith(_prefix))
        .map((k) => SyncOp.fromJson(jsonDecode(_kv.read(k)!) as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return ops;
  }

  int get length => all().length;
}

/// Infraestructura offline compartida por los repositorios y el SyncRunner.
class OfflineInfra {
  OfflineInfra({required this.cache, required this.queue, required this.connectivity});
  final OfflineCache cache;
  final SyncQueue queue;
  final ConnectivityService connectivity;
}

/// Estado de conexión. Se abstrae para inyectar un fake en pruebas.
abstract interface class ConnectivityService {
  /// Mejor estimación del estado actual (puede estar desactualizada; las
  /// escrituras igual reintentan por try/catch).
  bool get isOnline;

  /// Notifica cuando se recupera la conexión (para disparar el sync).
  Stream<bool> get onChange;
}
