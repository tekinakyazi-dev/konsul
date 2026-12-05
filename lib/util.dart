import 'config.dart';

/// Nöbet günü: saat [AppConfig.shiftChangeHour]'dan önce dünün nöbeti geçerlidir.
DateTime currentShiftDate() {
  final now = DateTime.now();
  final d = DateTime(now.year, now.month, now.day);
  return now.hour < AppConfig.shiftChangeHour ? d.subtract(const Duration(days: 1)) : d;
}

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Türkçe karakterlerden bağımsız arama için sadeleştirme.
String norm(String s) => s
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('i̇', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c');

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final f = parts.first.substring(0, 1);
  final l = parts.length > 1 ? parts.last.substring(0, 1) : '';
  return (f + l).toUpperCase();
}
