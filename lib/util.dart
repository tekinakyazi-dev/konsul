import 'config.dart';

/// Ekran görüntüsü testleri saati sabitleyebilsin diye değiştirilebilir.
DateTime Function() clock = DateTime.now;

/// Nöbet günü: saat [AppConfig.shiftChangeHour]'dan önce dünün nöbeti geçerlidir.
DateTime currentShiftDate() {
  final now = clock();
  final d = DateTime(now.year, now.month, now.day);
  return now.hour < AppConfig.shiftChangeHour ? d.subtract(const Duration(days: 1)) : d;
}

/// Sahnenin saati. Geçmiş nöbet şafakta biter, gelecek nöbet sabah başlar;
/// günler arasında kesintisiz arttığı için gün değişince gökyüzü döner.
double sceneHour(DateTime shiftDate) {
  final base = DateTime.utc(shiftDate.year, shiftDate.month, shiftDate.day).millisecondsSinceEpoch / 3600000;
  final cur = currentShiftDate();
  if (!sameDay(shiftDate, cur)) return shiftDate.isBefore(cur) ? base + 31.6 : base + 8.6;
  final now = clock();
  final h = now.hour + now.minute / 60;
  return base + (h < AppConfig.shiftChangeHour ? h + 24 : h);
}

/// Nöbet devrine kalan süre, cümle olarak.
String handoverText() {
  final now = clock();
  final add = now.hour >= AppConfig.shiftChangeHour ? 1 : 0;
  final m = DateTime(now.year, now.month, now.day + add, AppConfig.shiftChangeHour).difference(now).inMinutes;
  final parts = [if (m >= 60) '${m ~/ 60} saat', if (m % 60 > 0) '${m % 60} dakika'];
  return parts.isEmpty ? 'Nöbet devri şimdi' : 'Nöbet devrine ${parts.join(' ')} var';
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

/// Numarayı okunur gruplar: 05321234567 -> 0532 123 45 67.
/// Tanımadığı biçimlere dokunmaz; yalnızca gösterim içindir.
String formatPhone(String p) {
  if (!RegExp(r'^[\d\s()\-]+$').hasMatch(p)) return p;
  var d = p.replaceAll(RegExp(r'\D'), '');
  if (d.length == 10 && d.startsWith('5')) d = '0$d';
  if (d.length != 11 || !d.startsWith('0')) return p;
  return '${d.substring(0, 4)} ${d.substring(4, 7)} ${d.substring(7, 9)} ${d.substring(9)}';
}
