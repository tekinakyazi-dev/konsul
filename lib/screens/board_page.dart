import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/favorites.dart';
import '../data/models.dart';
import '../services/widget_sync.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/common.dart';
import '../widgets/date_bar.dart';

/// "Güncel" sekmesi: yalnızca görüntüleme. Nöbetçi konsültanlar bölüm bölüm.
/// Yıldızlanan bölümler en üstte "Sık baktıklarım" olarak durur.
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
      body: ValueListenableBuilder<Set<String>>(
        valueListenable: favorites,
        builder: (context, favs, _) => DayData(
          date: widget.date,
          loading: const SkeletonList(top: 260),
          builder: (context, deps, byDep) {
            bool hasC(Department d) => (byDep[d.id] ?? []).isNotEmpty;
            bool match(Department d) =>
                _q.isEmpty || norm(d.name).contains(_q) || (byDep[d.id] ?? []).any((c) => norm(c.name).contains(_q));

            // (ana dal, gösterilecek yan dallar, ana dalın kendi satırları gösterilsin mi)
            final favCards = <(Department, List<Department>, bool)>[];
            final shown = <(Department, List<Department>, bool)>[];
            final empty = <Department>[];
            for (final n in buildTree(deps)) {
              if (_cat != 'Tümü' && n.dep.category != _cat) continue;
              final parentHit = _q.isNotEmpty && norm(n.dep.name).contains(_q);
              final isFav = favs.contains(n.dep.id);
              final showParent = (hasC(n.dep) || isFav) && (parentHit || match(n.dep));
              final kids = n.children
                  .where((k) => (hasC(k) || favs.contains(k.id)) && (parentHit || match(k)))
                  .toList();
              final entry = (n.dep, kids, showParent);
              if (isFav || kids.any((k) => favs.contains(k.id))) {
                if (showParent || kids.isNotEmpty) favCards.add(entry);
              } else if (showParent || kids.isNotEmpty) {
                shown.add(entry);
              }
              for (final d in n.all) {
                if (!hasC(d) && !favs.contains(d.id) && (parentHit || match(d))) empty.add(d);
              }
            }
            if (sameDay(widget.date, currentShiftDate())) {
              WidgetsBinding.instance.addPostFrameCallback((_) => WidgetSync.update(widget.date, deps, byDep));
            }
            final filled = deps.where(hasC).length;
            final total = byDep.values.fold<int>(0, (a, l) => a + l.length);
            final last = byDep.values
                .expand((l) => l)
                .map((c) => c.updatedAt)
                .whereType<DateTime>()
                .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);

            Widget card(int i, (Department, List<Department>, bool) e) => _Constrained(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: FadeSlideIn(
                      index: i,
                      child: _DeptCard(
                        dep: e.$1,
                        own: e.$3 ? (byDep[e.$1.id] ?? const []) : const [],
                        subs: [for (final k in e.$2) (k, byDep[k.id] ?? const <Consultant>[])],
                        favs: favs,
                      ),
                    ),
                  ),
                );

            return CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: GradientHeader(
                  title: 'Nöbetçi konsültanlar',
                  subtitle: 'Bölüm bölüm, canlı güncellenir',
                  children: [
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      HeaderStat(icon: Icons.groups_rounded, label: '$total hekim'),
                      HeaderStat(icon: Icons.apartment_rounded, label: '$filled / ${deps.length} bölüm'),
                      if (last != null)
                        HeaderStat(
                            icon: Icons.update_rounded,
                            label: 'Son ${DateFormat('HH:mm', 'tr_TR').format(last)}'),
                    ]),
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
                    padding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
                    child: Row(spacing: 8, children: [
                      for (final c in ['Tümü', ...categories])
                        ChoiceChip(
                          avatar: c == 'Tümü'
                              ? null
                              : CircleAvatar(radius: 5, backgroundColor: categoryColor(cs, c)),
                          label: Text(c == 'Destek' ? 'Destek / Lab' : c),
                          selected: _cat == c,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _cat = c),
                        ),
                    ]),
                  ),
                ),
              ),
              if (favCards.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: _Constrained(
                    child: SectionLabel('Sık baktıklarım', color: const Color(0xFFF5B301)),
                  ),
                ),
                SliverList.builder(itemCount: favCards.length, itemBuilder: (_, i) => card(i, favCards[i])),
                if (shown.isNotEmpty)
                  SliverToBoxAdapter(child: _Constrained(child: SectionLabel('Tüm nöbetçiler'))),
              ],
              if (shown.isEmpty && favCards.isEmpty)
                SliverToBoxAdapter(
                  child: EmptyState(
                    icon: Icons.event_busy_rounded,
                    title: _q.isEmpty ? 'Bu gün için henüz kimse girilmedi' : 'Sonuç bulunamadı',
                    text: _q.isEmpty
                        ? 'Konsültanları "Giriş" sekmesinden ekleyebilirsiniz.'
                        : 'Farklı bir bölüm ya da hekim adı deneyin.',
                  ),
                ),
              SliverList.builder(
                itemCount: shown.length,
                itemBuilder: (_, i) => card(i + favCards.length, shown[i]),
              ),
              if (favs.isEmpty && shown.isNotEmpty)
                SliverToBoxAdapter(
                  child: _Constrained(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Row(spacing: 6, children: [
                        Icon(Icons.star_outline_rounded, size: 18, color: cs.outline),
                        Expanded(
                          child: Text('İpucu: Sık baktığınız bölümün yıldızına dokunun, en üste sabitlensin.',
                              style: TextStyle(fontSize: 12.5, color: cs.outline)),
                        ),
                      ]),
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
  const _DeptCard({required this.dep, required this.own, required this.subs, required this.favs});
  final Department dep;
  final List<Consultant> own;
  final List<(Department, List<Consultant>)> subs;
  final Set<String> favs;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = categoryColor(cs, dep.category);
    final rows = <Widget>[];

    Widget star(Department d, {double size = 22}) {
      final on = favs.contains(d.id);
      return IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: on ? 'Sabitlemeyi kaldır' : 'En üste sabitle',
        onPressed: () => toggleFavorite(d.id),
        icon: Icon(on ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size, color: on ? const Color(0xFFF5B301) : cs.outline),
      );
    }

    Widget emptyLine() => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(spacing: 8, children: [
            Icon(Icons.hourglass_empty_rounded, size: 18, color: cs.error),
            Text('Bu gün için henüz girilmedi', style: TextStyle(color: cs.error, fontWeight: FontWeight.w600)),
          ]),
        );

    void addRows(List<Consultant> list, String deptName) {
      for (var i = 0; i < list.length; i++) {
        if (i > 0) rows.add(const Divider(indent: 58));
        rows.add(ConsultantRow(c: list[i], department: deptName));
      }
    }

    if (own.isNotEmpty) {
      addRows(own, dep.name);
    } else if (favs.contains(dep.id) && subs.isEmpty) {
      rows.add(emptyLine());
    }
    for (final (sub, list) in subs) {
      rows.add(Container(
        margin: EdgeInsets.only(top: rows.isEmpty ? 4 : 12, bottom: 2),
        padding: const EdgeInsets.fromLTRB(10, 2, 2, 2),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
        child: Row(spacing: 6, children: [
          Icon(Icons.subdirectory_arrow_right_rounded, size: 18, color: color),
          Expanded(child: Text(sub.name, style: const TextStyle(fontWeight: FontWeight.w800))),
          star(sub, size: 19),
        ]),
      ));
      if (list.isEmpty) {
        rows.add(emptyLine());
      } else {
        addRows(list, '${dep.name} · ${sub.name}');
      }
    }
    final count = own.length + subs.fold<int>(0, (a, s) => a + s.$2.length);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [color.withValues(alpha: 0.14), color.withValues(alpha: 0.0)]),
          ),
          child: Row(spacing: 10, children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(11)),
              child: Icon(switch (dep.category) {
                'Cerrahi' => Icons.healing_rounded,
                'Destek' => Icons.biotech_rounded,
                _ => Icons.medical_services_rounded,
              }, color: Colors.white, size: 19),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(dep.name,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                Text('${dep.category} · $count nöbetçi',
                    style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600, fontSize: 12)),
              ]),
            ),
            star(dep),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 12, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
        ),
      ]),
    );
  }
}
