import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../widgets/buttons.dart';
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

  Future<void> _undo(List<HistoryEntry> group) async {
    final h = group.first;
    final n = group.length;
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
        content: Text(n > 1 ? '$what Bu işlem $n günü birden kapsıyor.' : what),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Geri al')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      var msg = '';
      for (var i = 0; i < n; i += 10) {
        msg = (await Future.wait(group.skip(i).take(10).map((e) => Repo.instance.restore(e.id)))).first;
      }
      if (n > 1) msg = '$n gün geri alındı';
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
              final list = groupHistory(all
                  .where((h) => switch (_filter) {
                        'Eklenen' => h.action == 'INSERT',
                        'Düzenlenen' => h.action == 'UPDATE',
                        'Silinen' => h.action == 'DELETE',
                        _ => true,
                      })
                  .toList());
              return RefreshIndicator(
                onRefresh: _reload,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          SegmentGroup<String>(
                            items: const [
                              ('Tümü', 'Tümü'),
                              ('Eklenen', 'Eklenen'),
                              ('Düzenlenen', 'Düzenlenen'),
                              ('Silinen', 'Silinen'),
                            ],
                            value: _filter,
                            onChanged: (f) => setState(() => _filter = f),
                          ),
                          const SizedBox(height: 14),
                          if (list.isEmpty)
                            const EmptyState(icon: Icons.history_rounded, title: 'Kayıt yok')
                          else
                            for (final (i, g) in list.indexed)
                              Container(
                                margin: EdgeInsets.only(bottom: i == list.length - 1 ? 0 : 2.5),
                                decoration: BoxDecoration(
                                    color: cs.card, borderRadius: groupRadius(first: i == 0, last: i == list.length - 1)),
                                child: _Row(group: g, dept: names[g.first.departmentId] ?? 'Silinmiş bölüm', onUndo: _undo),
                              ),
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text('Son ${all.length} değişiklik gösteriliyor.',
                                textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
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
  const _Row({required this.group, required this.dept, required this.onUndo});
  final List<HistoryEntry> group;
  HistoryEntry get h => group.first;
  final String dept;
  final ValueChanged<List<HistoryEntry>> onUndo;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (IconData icon, Color color, String verb) = switch (h.action) {
      'INSERT' => (Icons.add_circle_rounded, cs.good, 'ekledi'),
      'DELETE' => (Icons.remove_circle_rounded, cs.error, 'sildi'),
      _ => (Icons.edit_rounded, cs.onSurfaceVariant, 'düzenledi'),
    };
    final when = DateFormat('d MMM HH:mm', 'tr_TR').format(h.at);
    final days = [for (final e in group) if (e.shiftDate.isNotEmpty) e.shiftDate]..sort();
    String day(String s) => DateFormat('d MMM', 'tr_TR').format(DateTime.parse(s));
    final shift = days.isEmpty
        ? ''
        : days.length == 1
            ? day(days.first)
            : '${day(days.first)} - ${day(days.last)} arası ${days.length} gün,';
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
        Icon(icon, color: color, size: 24),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 3, children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: h.by.isEmpty ? 'Biri' : h.by, style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: ' $verb'),
            ])),
            Text('${h.title} ${h.name}', style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('$dept${shift.isEmpty ? '' : ', $shift${days.length > 1 ? ' sabit' : ' nöbeti'}'}',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
            for (final c in h.changes)
              Text(c, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5)),
            Text(when, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          ]),
        ),
        TextButton.icon(
          onPressed: () => onUndo(group),
          icon: const Icon(Icons.undo_rounded, size: 18),
          label: const Text('Geri al'),
        ),
      ]),
    );
  }
}
