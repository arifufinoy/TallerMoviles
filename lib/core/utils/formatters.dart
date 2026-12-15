/// Formatos en español sin depender del paquete intl.
class Fmt {
  Fmt._();

  static const _days = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
  static const _months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  static String two(int n) => n.toString().padLeft(2, '0');

  /// 125 s → "02:05"; 3725 s → "1:02:05"
  static String clock(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  /// 3725 s → "1 h 02 min"; 600 s → "10 min"; 40 s → "40 s"
  static String duration(Duration d) {
    if (d.inMinutes == 0) return '${d.inSeconds} s';
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    return h > 0 ? '$h h ${two(m)} min' : '$m min';
  }

  /// 850 → "850 m"; 2350 → "2,35 km"
  static String distance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(2).replaceAll('.', ',')} km';
  }

  /// 12345 → "12.345"
  static String thousands(int n) {
    final s = n.abs().toString();
    final buf = StringBuffer(n < 0 ? '-' : '');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  /// "lun 14 dic · 18:40"
  static String dateTime(DateTime t) {
    final l = t.toLocal();
    return '${_days[l.weekday - 1]} ${l.day} ${_months[l.month - 1]} · '
        '${two(l.hour)}:${two(l.minute)}';
  }

  /// "14 dic 2026"
  static String date(DateTime t) {
    final l = t.toLocal();
    return '${l.day} ${_months[l.month - 1]} ${l.year}';
  }

  /// "18:40"
  static String time(DateTime t) {
    final l = t.toLocal();
    return '${two(l.hour)}:${two(l.minute)}';
  }

  /// Ritmo en min/km a partir de m/s: 2.5 m/s → "6:40 /km"
  static String pace(double metersPerSecond) {
    if (metersPerSecond <= 0.3) return '--:-- /km';
    final secPerKm = (1000 / metersPerSecond).round();
    return '${secPerKm ~/ 60}:${two(secPerKm % 60)} /km';
  }
}
