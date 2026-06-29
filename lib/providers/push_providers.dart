import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_config.dart';
import '../core/push/push_service.dart';

/// Servicio de notificaciones push (FCM). Null en modo mock (sin Supabase): no
/// hay servidor que mande push ni dónde guardar el token.
final pushServiceProvider = Provider<PushService?>((ref) {
  if (!AppConfig.useSupabase) return null;
  return PushService(Supabase.instance.client);
});
