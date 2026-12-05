import 'package:flutter/material.dart';

import '../data/models.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/common.dart';
import '../widgets/date_bar.dart';

/// "Güncel" sekmesi: yalnızca görüntüleme. Nöbetçi konsültanlar bölüm bölüm.
class BoardPage extends StatefulWidget {
  const BoardPage({super.key, required this.date, required this.onDate});
  final DateTime date;
  final ValueChanged<DateTime> onDate;

  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  String _q = '';
  String _cat = 'Tümü';
  bool _showEmpty = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: DayData(
        date: widget.date,
        builder: (context, deps, byDep) {
          bool hasC(Department d) => (byDep[d.id] ?? []).isNotEmpty;
          bool match(Department d) =>
              _q.isEmpty || norm(d.name).contains(_q) || (byDep[d.id] ?? []).any((c) => norm(c.name).contains(_q));

          // Ana bilim dalı + yan dalları birlikte; arama ve kategori filtresi uygulanır
          final shown = <(Department, List<Department>, bool)>[]; // (ana dal, gösterilecek yan dallar, ana dal satırları)
          final empty = <Department>[];
          for (final n in buildTree(deps)) {
            if (_cat != 'Tümü' && n.dep.category != _cat) continue;
            final parentHit = _q.isNotEmpty && norm(n.dep.name).contains(_q);
            final showParent = hasC(n.dep) && (parentHit || match(n.dep));
            final kids = n.children.where((k) => hasC(k) && (parentHit || match(k))).toList();
            if (showParent || kids.isNotEmpty) shown.add((n.dep, kids, showParent));
            for (final d in n.all) {
              if (!hasC(d) && (parentHit || match(d))) empty.add(d);
            }
          }
          final filledCount = shown.fold<int>(0, (a, e) => a + e.$2.length + (e.$3 ? 1 : 0));
          final total = byDep.values.fold<int>(0, (a, l) => a + l.length);

          return CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: GradientHeader(
                title: 'Nöbetçi konsültanlar',
                subtitle: '$total hekim · $filledCount bölüm',
                children: [
                  DateBar(date: widget.date, onChanged: widget.onDate, onDark: true),
                  HeaderSearch(
                    hint: 'Bölüm veya hekim ara',
                    onChanged: (v) => setState(() => _q = norm(v.trim())),
                  ),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: _Constrained(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(0, 14, 0, 0),
                  child: Row(spacing: 8, children: [
                    for (final c in ['Tümü', ...categories])
                      ChoiceChip(
                        label: Text(c == 'Destek' ? 'Destek / Lab' : c),
                        selected: _cat == c,
                        onSelected: (_) => setState(() => _cat = c),
                      ),
                  ]),
                ),
              ),
            ),
            if (shown.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.event_busy_rounded,
                  title: _q.isEmpty ? 'Bu gün için henüz kimse girilmedi' : 'Sonuç bulunamadı',
                  text: _q.isEmpty ? 'Konsültanları "Giriş" sekmesinden ekleyebilirsiniz.' : null,
                ),
              ),
            SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (_, i) => _Constrained(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _DeptCard(
                    dep: shown[i].$1,
                    own: shown[i].$3 ? byDep[shown[i].$1.id]! : const [],
                    subs: [for (final k in shown[i].$2) (k, byDep[k.id]!)],
                  ),
                ),
              ),
            ),
            if (empty.isNotEmpty)
              SliverToBoxAdapter(
                child: _Constrained(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: TextButton.icon(
                      onPressed: () => setState(() => _showEmpty = !_showEmpty),
                      icon: Icon(_showEmpty ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                      label: Text('Girilmemiş ${empty.length} bölüm'),
                      style: TextButton.styleFrom(foregroundColor: cs.onSurfaceVariant),
                    ),
                  ),
                ),
              ),
            if (_showEmpty)
              SliverToBoxAdapter(
                child: _Constrained(
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final d in empty)
                      Chip(
                        avatar: Icon(Icons.remove_circle_outline, size: 16, color: cs.outline),
                        label: Text(d.name, style: TextStyle(color: cs.onSurfaceVariant)),
                      ),
                  ]),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ]);
        },
      ),
    );
  }
}

class _Constrained extends StatelessWidget {
  const _Constrained({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child),
        ),
      );
}

class _DeptCard extends StatelessWidget {
  const _DeptCard({required this.dep, required this.own, required this.subs});
  final Department dep;
  final List<Consultant> own;
  final List<(Department, List<Consultant>)> subs;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = categoryColor(cs, dep.category);
    final rows = <Widget>[];
    void addRows(List<Consultant> list) {
      for (var i = 0; i < list.length; i++) {
        if (i > 0) rows.add(const Divider());
        rows.add(ConsultantRow(c: list[i]));
      }
    }

    addRows(own);
    for (final (sub, list) in subs) {
      rows.add(Container(
        margin: EdgeInsets.only(top: rows.isEmpty ? 6 : 12, bottom: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(10)),
        child: Row(spacing: 6, children: [
          Icon(Icons.subdirectory_arrow_right_rounded, size: 18, color: color),
          Expanded(
            child: Text(sub.name, style: TextStyle(fontWeight: FontWeight.w800, color: color)),
          ),
        ]),
      ));
      addRows(list);
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 5))),
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(dep.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ),
            Text(dep.category, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
          ]),
          const SizedBox(height: 2),
          ...rows,
        ]),
      ),
    );
  }
}
