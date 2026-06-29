/// Traduce los errores técnicos de autenticación (Supabase) a mensajes humanos
/// en español mexicano. Nunca mostrar el error crudo al usuario.
String friendlyAuthMessage(Object error) {
  final raw = error.toString().toLowerCase();

  bool has(String s) => raw.contains(s);

  if (has('invalid login') || has('invalid credentials') || has('invalid_grant')) {
    return 'Correo o contraseña incorrectos.';
  }
  if (has('email not confirmed') || has('not confirmed')) {
    return 'Tu correo aún no está confirmado. Ábrelo y confírmalo para entrar.';
  }
  if (has('already registered') || has('already exists') || has('user_already_exists')) {
    return 'Ese correo ya tiene una cuenta. Intenta entrar o recupera tu contraseña.';
  }
  if (has('password should be') || has('weak password') || has('at least 6')) {
    return 'La contraseña es muy corta.';
  }
  if (has('token has expired') || has('expired') || has('invalid otp') || has('otp')) {
    return 'El código expiró o es inválido. Pide uno nuevo.';
  }
  if (has('rate limit') || has('too many') || has('over_email_send')) {
    return 'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.';
  }
  if (has('socket') ||
      has('failed host') ||
      has('network') ||
      has('timeout') ||
      has('clientexception') ||
      has('connection')) {
    return 'Sin conexión. Revisa tu internet e inténtalo de nuevo.';
  }
  if (has('user not found')) {
    return 'No encontramos una cuenta con ese correo.';
  }
  return 'No se pudo completar. Inténtalo de nuevo.';
}
