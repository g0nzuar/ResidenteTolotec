import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

import 'local_store.dart';

/// [ConnectivityService] real respaldado por `connectivity_plus`.
///
/// Mantiene el último estado conocido y emite por [onChange] cuando cambia
/// (true = hay conexión). El SyncRunner se suscribe para sincronizar al
/// recuperar señal.
class RealConnectivityService implements ConnectivityService {
  RealConnectivityService() {
    _sub = Connectivity().onConnectivityChanged.listen((results) {
      _online = _isOnline(results);
      _controller.add(_online);
    });
    // Estado inicial.
    Connectivity().checkConnectivity().then((results) {
      _online = _isOnline(results);
      _controller.add(_online);
    });
  }

  bool _online = true;
  final _controller = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _sub;

  static bool _isOnline(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  @override
  bool get isOnline => _online;

  @override
  Stream<bool> get onChange => _controller.stream;

  void dispose() {
    _sub?.cancel();
    _controller.close();
  }
}

/// ¿El error vino de falta de conexión (vale la pena encolar y reintentar) o es
/// un error del servidor (RLS, validación) que NO debe reintentarse en bucle?
///
/// Solo encolamos en errores de red; los demás se propagan a la UI.
bool isOfflineError(Object e) {
  if (e is SocketException || e is TimeoutException) return true;
  final s = e.toString();
  return s.contains('SocketException') ||
      s.contains('Failed host lookup') ||
      s.contains('ClientException') ||
      s.contains('Connection closed') ||
      s.contains('Connection refused') ||
      s.contains('Network is unreachable');
}
