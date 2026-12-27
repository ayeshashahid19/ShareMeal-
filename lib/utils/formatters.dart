import 'package:intl/intl.dart';

String formatDate(DateTime? d) =>
    d == null ? 'Just now' : DateFormat('d MMM yyyy').format(d);

String formatDateTime(DateTime? d) =>
    d == null ? 'Just now' : DateFormat('d MMM, h:mm a').format(d);

String formatKm(double km) =>
    km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1)} km';

/// "in 3 h 20 min", "in 2 days" or "ended".
String timeLeft(DateTime deadline, DateTime now) {
  final d = deadline.difference(now);
  if (d.inMinutes <= 0) return 'ended';
  if (d.inHours < 1) return 'in ${d.inMinutes} min';
  if (d.inDays < 1) return 'in ${d.inHours} h ${d.inMinutes % 60} min';
  return 'in ${d.inDays} ${d.inDays == 1 ? 'day' : 'days'}';
}

/// "  lahore cantt " -> "Lahore Cantt", so city names match.
String titleCase(String s) => s
    .trim()
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
    .join(' ');
