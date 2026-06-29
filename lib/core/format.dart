/// Formato de fechas y horas en español mexicano, sin dependencias de `intl`
/// (para no inicializar locales). Lenguaje humano, legible para 55+.
///
/// Las fechas que vienen de Supabase son UTC; aquí se convierten a hora local
/// antes de mostrarlas.
library;

const _meses = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];

/// Solo la fecha: "28 jun 2026".
String formatDate(DateTime? dt) {
  if (dt == null) return '—';
  final d = dt.toLocal();
  return '${d.day} ${_meses[d.month - 1]} ${d.year}';
}

/// Fecha + hora: "28 jun 2026, 3:45 p.m.".
String formatDateTime(DateTime? dt) {
  if (dt == null) return '—';
  final d = dt.toLocal();
  return '${formatDate(dt)}, ${_formatTime(d)}';
}

String _formatTime(DateTime d) {
  final isPm = d.hour >= 12;
  var h = d.hour % 12;
  if (h == 0) h = 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${isPm ? 'p.m.' : 'a.m.'}';
}
