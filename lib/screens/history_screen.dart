import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../widgets/common.dart';

/// Yönetici: kim, neyi, ne zaman değiştirdi; tek dokunuşla geri alma.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<HistoryEntry>> _f = Repo.instance.history();
  late final Stream<List<Department>> _deps = Repo.instance.departments();
  String _filter = 'Tümü';

  Future<void> _reload() async {
    final f = Repo.instance.history();
    setState(() => _f = f);
    await f;
  }

  Future<void> _undo(HistoryEntry h) async {
    final what = switch (h.action) {
      'DELETE' => 'Silinen "${h.name}" kaydı geri eklenecek.',
      'UPDATE' => '"${h.name}" kaydı bu değişiklikten önceki haline dönecek.',
      _ => 'Eklenen "${h.name}" kaydı kaldırılacak.',
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.undo_rounded),
        title: const Text('Geri alınsın mı?'),
        content: Text(what),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Geri al')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final msg = await Repo.instance.restore(h.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      _reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(trError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Değişiklik geçmişi')),
      body: StreamBuilder<List<Department>>(
        stream: _deps,
        builder: (context, d) {
          final names = {for (final x in d.data ?? <Department>[]) x.id: x.name};
          return FutureBuilder<List<HistoryEntry>>(
            future: _f,
            builder: (context, s) {
              if (s.hasError) {
                final msg = '${s.error}';
                final notSetUp = msg.contains('permission') || msg.contains('42501') || msg.contains('restore_consultant');
                return EmptyState(
                  icon: Icons.history_toggle_off_rounded,
                  title: notSetUp ? 'Geçmiş henüz açılmamış' : 'Yüklenemedi',
                  text: notSetUp
                      ? 'Supabase SQL Editor\'de supabase/gecmis.sql dosyasını bir kez çalıştırın.'
                      : trError(s.error!),
                  action: OutlinedButton.icon(
                      onPressed: _reload, icon: const Icon(Icons.refresh_rounded), label: const Text('Tekrar dene')),
                );
              }
              if (!s.hasData) return const SkeletonList();
              final all = s.data!;
              final list = all
                  .where((h) => switch (_filter) {
                        'Eklenen' => h.action == 'INSERT',
                        'Düzenlenen' => h.action == 'UPDATE',
                        'Silinen' => h.action == 'DELETE',
                        _ => true,
                      })
                  .toList();
              return RefreshIndicator(
                onRefresh: _reload,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(spacing: 8, children: [
                              for (final f in ['Tümü', 'Eklenen', 'Düzenlenen', 'Silinen'])
                                ChoiceChip(
                                  label: Text(f),
                                  selected: _filter == f,
                                  showCheckmark: false,
                                  onSelected: (_) => setState(() => _filter = f),
                                ),
                            ]),
                          ),
                          const SizedBox(height: 8),
                          if (list.isEmpty)
                            const EmptyState(icon: Icons.history_rounded, title: 'Kayıt yok')
                          else
                            Card(
                              clipBehavior: Clip.antiAlias,
                              child: Column(children: [
                                for (var i = 0; i < list.length; i++) ...[
                                  if (i > 0) const Divider(indent: 64),
                                  _Row(h: list[i], dept: names[list[i].departmentId] ?? 'Silinmiş bölüm', onUndo: _undo),
                                ],
                              ]),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text('Son ${all.length} değişiklik gösteriliyor.',
                                textAlign: TextAlign.center, style: TextStyle(color: cs.outline, fontSize: 12)),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.h, required this.dept, required this.onUndo});
  final HistoryEntry h;
  final String dept;
  final ValueChanged<HistoryEntry> onUndo;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (IconData icon, Color color, String verb) = switch (h.action) {
      'INSERT' => (Icons.add_circle_rounded, const Color(0xFF16A34A), 'ekledi'),
      'DELETE' => (Icons.remove_circle_rounded, cs.error, 'sildi'),
      _ => (Icons.edit_rounded, const Color(0xFFE08A00), 'düzenledi'),
    };
    final when = DateFormat('d MMM HH:mm', 'tr_TR').format(h.at);
    final shift = h.shiftDate.isEmpty ? '' : DateFormat('d MMM', 'tr_TR').format(DateTime.parse(h.shiftDate));
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: color, size: 22),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 3, children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: h.by.isEmpty ? 'Biri' : h.by, style: const TextStyle(fontWeight: FontWeight.w800)),
              TextSpan(text: ' $verb'),
            ])),
            Text('${h.title} ${h.name}', style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('$dept${shift.isEmpty ? '' : ' · $shift nöbeti'}',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
            for (final c in h.changes)
              Text(c, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5, fontStyle: FontStyle.italic)),
            Text(when, style: TextStyle(color: cs.outline, fontSize: 12)),
          ]),
        ),
        TextButton.icon(
          onPressed: () => onUndo(h),
          icon: const Icon(Icons.undo_rounded, size: 18),
          label: const Text('Geri al'),
        ),
      ]),
    );
  }
}
