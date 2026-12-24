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
  final _stale = ValueNotifier<DateTime?>(null);
  String _cat = 'Tümü';
  bool _showEmpty = false;

  @override
  void dispose() {
    _stale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      bottomNavigationBar: StaleBanner(stale: _stale),
      body: ValueListenableBuilder<Set<String>>(
        valueListenable: favorites,
        builder: (context, favs, _) => DayData(
          date: widget.date,
          stale: _stale,
          loading: const SkeletonList(top: 200),
          builder: (context, deps, byDep, loaded) {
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
            if (loaded && sameDay(widget.date, currentShiftDate())) {
              WidgetsBinding.instance.addPostFrameCallback((_) => WidgetSync.update(widget.date, deps, byDep));
            }
            final filled = deps.where(hasC).length;
            final total = byDep.values.fold<int>(0, (a, l) => a + l.length);
            final last = byDep.values
                .expand((l) => l)
                .map((c) => c.updatedAt)
                .whereType<DateTime>()
                .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);

            Widget card((Department, List<Department>, bool) e) => _Constrained(
                  child: _DeptBlock(
                    dep: e.$1,
                    own: e.$3 ? (byDep[e.$1.id] ?? const []) : const [],
                    subs: [for (final k in e.$2) (k, byDep[k.id] ?? const <Consultant>[])],
                    favs: favs,
                  ),
                );

            return CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: PageHeader(
                  title: 'Nöbetçi konsültanlar',
                  subtitle: !loaded
                      ? 'Liste yükleniyor…'
                      : [
                          '$total hekim',
                          '$filled / ${deps.length} bölüm girildi',
                          if (last != null) 'son giriş ${DateFormat('HH:mm', 'tr_TR').format(last)}',
                        ].join(' · '),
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
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
                    child: Row(spacing: 8, children: [
                      for (final c in ['Tümü', ...categories])
                        ChoiceChip(
                          label: Text(c == 'Destek' ? 'Destek / Lab' : c),
                          selected: _cat == c,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _cat = c),
                        ),
                    ]),
                    ),
                  ),
                ),
              ),
              if (!loaded)
                SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: const SizedBox(height: 480, child: SkeletonList()),
                    ),
                  ),
                )
              else ...[
              if (favCards.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: _Constrained(
                    child: SectionLabel('Sık baktıklarım'),
                  ),
                ),
                SliverList.builder(itemCount: favCards.length, itemBuilder: (_, i) => card(favCards[i])),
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
                itemBuilder: (_, i) => card(shown[i]),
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
                              style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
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
                          label: Text(d.name, style: TextStyle(color: cs.onSurfaceVariant)),
                        ),
                    ]),
                  ),
                ),
              ],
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

/// Bir bölüm: adı, sabitleme yıldızı, altında nöbetçileri ve yan dalları.
class _DeptBlock extends StatelessWidget {
  const _DeptBlock({required this.dep, required this.own, required this.subs, required this.favs});
  final Department dep;
  final List<Consultant> own;
  final List<(Department, List<Consultant>)> subs;
  final Set<String> favs;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;

    Widget heading(Department d, {bool sub = false}) {
      final on = favs.contains(d.id);
      return Row(children: [
        Expanded(
          child: Text(d.name,
              style: sub
                  ? t.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)
                  : t.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 17, color: cs.primary)),
        ),
        IconButton(
          tooltip: on ? '${d.name}: sabitlemeyi kaldır' : '${d.name}: en üste sabitle',
          onPressed: () => toggleFavorite(d.id),
          icon: Icon(on ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 24, color: on ? pinYellow : cs.onSurfaceVariant),
        ),
      ]);
    }

    final missing = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text('Bu gün için henüz girilmedi', style: TextStyle(color: cs.error, fontWeight: FontWeight.w600)),
    );

    return Container(
      padding: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        heading(dep),
        for (final c in own) ConsultantRow(c: c, department: dep.name),
        if (own.isEmpty && favs.contains(dep.id) && subs.isEmpty) missing,
        for (final (sub, list) in subs)
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              heading(sub, sub: true),
              if (list.isEmpty) missing,
              for (final c in list) ConsultantRow(c: c, department: '${dep.name} · ${sub.name}'),
            ]),
          ),
      ]),
    );
  }
}
