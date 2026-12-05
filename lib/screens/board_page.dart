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
          final visible = deps.where((d) {
            if (_cat != 'Tümü' && d.category != _cat) return false;
            if (_q.isEmpty) return true;
            return norm(d.name).contains(_q) || (byDep[d.id] ?? []).any((c) => norm(c.name).contains(_q));
          }).toList();
          final filled = visible.where((d) => (byDep[d.id] ?? []).isNotEmpty).toList();
          final empty = visible.where((d) => (byDep[d.id] ?? []).isEmpty).toList();
          final total = byDep.values.fold<int>(0, (a, l) => a + l.length);

          return CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: GradientHeader(
                title: 'Nöbetçi konsültanlar',
                subtitle: '$total hekim · ${filled.length} bölüm',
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
            if (filled.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.event_busy_rounded,
                  title: _q.isEmpty ? 'Bu gün için henüz kimse girilmedi' : 'Sonuç bulunamadı',
                  text: _q.isEmpty ? 'Konsültanları "Giriş" sekmesinden ekleyebilirsiniz.' : null,
                ),
              ),
            SliverList.builder(
              itemCount: filled.length,
              itemBuilder: (_, i) => _Constrained(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _DeptCard(dep: filled[i], list: byDep[filled[i].id]!),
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
  const _DeptCard({required this.dep, required this.list});
  final Department dep;
  final List<Consultant> list;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = categoryColor(cs, dep.category);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 5, color: color),
          Expanded(
            child: Padding(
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
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) const Divider(),
                  ConsultantRow(c: list[i]),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
