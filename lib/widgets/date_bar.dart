import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Nöbet günü seçici: ‹ 5 Aralık Cumartesi ›
class DateBar extends StatelessWidget {
  const DateBar({super.key, required this.date, required this.onChanged});
  final DateTime date;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final label = DateFormat('d MMMM EEEE', 'tr_TR').format(date);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () => onChanged(date.subtract(const Duration(days: 1))),
        ),
        Expanded(
          child: TextButton.icon(
            icon: const Icon(Icons.event),
            label: Text('Nöbet günü: $label', style: const TextStyle(fontWeight: FontWeight.w600)),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime(2024),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) onChanged(picked);
            },
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: () => onChanged(date.add(const Duration(days: 1))),
        ),
      ]),
    );
  }
}
