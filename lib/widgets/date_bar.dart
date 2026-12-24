import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../util.dart';

/// Nöbet günü seçici:  ‹  Bugün · 5 Ara Cmt  ›
/// [onDark] true ise renkli başlık üzerinde beyaz görünür.
class DateBar extends StatelessWidget {
  const DateBar({super.key, required this.date, required this.onChanged, this.onDark = false});
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  final bool onDark;

  String _relative() {
    final cur = currentShiftDate();
    if (sameDay(date, cur)) return 'Bugünkü nöbet';
    if (sameDay(date, cur.subtract(const Duration(days: 1)))) return 'Dünkü nöbet';
    if (sameDay(date, cur.add(const Duration(days: 1)))) return 'Yarınki nöbet';
    return 'Nöbet günü';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = onDark ? Colors.white : cs.onSurface;
    final bg = onDark ? Colors.white.withValues(alpha: 0.14) : cs.surfaceContainerHighest.withValues(alpha: 0.6);
    final label = DateFormat('d MMMM EEEE', 'tr_TR').format(date);
    final isCurrent = sameDay(date, currentShiftDate());

    return Container(
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        IconButton(
          tooltip: 'Önceki gün',
          color: fg,
          icon: const Icon(Icons.chevron_left_rounded),
          onPressed: () => onChanged(date.subtract(const Duration(days: 1))),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime(2024),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) onChanged(picked);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                Text(_relative(), style: TextStyle(fontSize: 12, color: fg.withValues(alpha: 0.88))),
                Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg)),
              ]),
            ),
          ),
        ),
        if (!isCurrent)
          IconButton(
            tooltip: 'Bugüne dön',
            color: fg,
            icon: const Icon(Icons.today_rounded),
            onPressed: () => onChanged(currentShiftDate()),
          ),
        IconButton(
          tooltip: 'Sonraki gün',
          color: fg,
          icon: const Icon(Icons.chevron_right_rounded),
          onPressed: () => onChanged(date.add(const Duration(days: 1))),
        ),
      ]),
    );
  }
}
