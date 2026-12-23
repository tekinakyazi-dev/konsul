import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import '../data/favorites.dart';
import '../data/models.dart';
import 'reminders.dart';

/// Güncel sekmesindeki bugünkü veriyi Android ana ekran widget'ına ve
/// hatırlatma bildirimlerine aktarır.
class WidgetSync {
  WidgetSync._();
  static String _last = '';

  static Future<void> update(DateTime shiftDate, List<Department> deps, Map<String, List<Consultant>> byDep) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final favs = favorites.value;
    final picked = favs.isNotEmpty
        ? deps.where((d) => favs.contains(d.id)).toList()
        : deps.where((d) => (byDep[d.id] ?? []).isNotEmpty).take(5).toList();

    final lines = <String>[];
    for (final d in picked.take(6)) {
      final list = byDep[d.id] ?? const <Consultant>[];
      if (list.isEmpty) {
        lines.add('• ${d.name}: girilmedi');
      } else {
        final c = list.first;
        final more = list.length > 1 ? ' (+${list.length - 1})' : '';
        lines.add('• ${d.name}: ${c.name}${c.phone.isEmpty ? '' : ' · ${c.phone}'}$more');
      }
    }
    if (lines.isEmpty) lines.add('Bugün için henüz nöbetçi girilmedi.');

    final title = favs.isNotEmpty ? 'Sık baktıklarım · bugün' : 'Bugünkü nöbetçiler';
    final body = lines.join('\n');
    final sig = '$title|$body';

    // Favorilerin hepsi doluysa bugünkü hatırlatma gereksiz
    if (favs.isNotEmpty && picked.isNotEmpty && picked.every((d) => (byDep[d.id] ?? []).isNotEmpty)) {
      Reminders.instance.allFilledToday(shiftDate);
    }

    if (sig == _last) return;
    _last = sig;
    try {
      await HomeWidget.saveWidgetData<String>('konsul_title', title);
      await HomeWidget.saveWidgetData<String>('konsul_body', body);
      await HomeWidget.saveWidgetData<String>(
          'konsul_time', 'Güncelleme ${DateFormat('d MMM HH:mm', 'tr_TR').format(DateTime.now())} · dokunun, açılsın');
      await HomeWidget.updateWidget(qualifiedAndroidName: 'com.konsul.konsul.KonsulWidget');
    } catch (e) {
      debugPrint('Widget güncellenemedi: $e');
    }
  }
}
