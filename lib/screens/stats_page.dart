import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/buttons.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/scene.dart';

/// "Pano" sekmesi: önce bugünkü doluluk, sonra gidişat, en son ayrıntı.
class StatsPage extends StatefulWidget {
  const StatsPage({super.key, required this.scroll});
  final ScrollController scroll;
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> with SingleTickerProviderStateMixin, EnterMotion {
  late final Stream<List<Department>> _deps = Repo.instance.departments();
  Future<List<Consultant>>? _range;
  List<Consultant>? _last;
  DateTime? _at;
  bool _visible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = TabVisible.of(context);
    if (v && !_visible) {
      playEnter(TabVisible.directionOf(context));
      // İlk açılışta ve bir dakikadan eskiyse yeniden okunur.
      if (_at == null || DateTime.now().difference(_at!).inSeconds > 60) _range = _load();
    }
    _visible = v;
  }

  Future<List<Consultant>> _load() async {
    final today = currentShiftDate();
    _at = DateTime.now();
    final l = await Repo.instance.consultantsBetween(today.subtract(const Duration(days: 29)), today);
    return _last = l;
  }

  Future<void> _refresh() async {
    final f = _load();
    setState(() => _range = f);
    try {
      await f;
    } catch (_) {
      // Hata sayfada gösterilir.
    }
  }

  @override
  Widget build(BuildContext context) {
    final edge = MediaQuery.paddingOf(context).top + SceneHeader.bandOf(bar: false);
    return StreamBuilder<List<Department>>(
      stream: _deps,
      builder: (context, d) => FutureBuilder<List<Consultant>>(
        future: _range,
        builder: (context, r) {
          final deps = d.data, cons = r.data ?? _last;
          final ready = deps != null && cons != null;
          final today = ymd(currentShiftDate());
          final filled =
              ready ? cons.where((c) => ymd(c.shiftDate) == today).map((c) => c.departmentId).toSet() : <String>{};
          final total = deps?.length ?? 0;
          final error = d.error ?? r.error;
          return RefreshIndicator(
            onRefresh: _refresh,
            edgeOffset: edge,
            child: CustomScrollView(
              controller: widget.scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SceneHeader(
                  top: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 0, 0),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                          HeadTitle(
                            size: 36,
                            child: ready && total > 0
                                ? CountText((filled.length * 100 / total).round(), format: (n) => '%$n dolu')
                                : const Text('Pano'),
                          ),
                          HeadNote(ready
                              ? 'Bugün $total bölümden ${filled.length} tanesi girildi'
                              : error == null
                                  ? 'Son 30 gün hesaplanıyor'
                                  : 'Veri alınamadı'),
                        ]),
                      ),
                      IconTile(
                        icon: Icons.refresh_rounded,
                        label: 'Yenile',
                        color: Colors.white.withValues(alpha: 0.2),
                        ink: Colors.white,
                        onTap: _refresh,
                      ),
                    ]),
                  ),
                ),
                if (ready)
                  SliverToBoxAdapter(
                      child: entering(HeaderWidth(child: _Body(deps: deps, cons: cons, filled: filled))))
                else if (error != null)
                  SliverToBoxAdapter(child: ErrorView(error: error))
                else
                  const SliverToBoxAdapter(
                      child: HeaderWidth(child: Padding(padding: EdgeInsets.only(top: 16), child: SkeletonRows()))),
                SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 24)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.deps, required this.cons, required this.filled});
  final List<Department> deps;
  final List<Consultant> cons;
  final Set<String> filled;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final today = currentShiftDate();

    // Son 14 gün: girilen bölüm sayısı
    final days = [for (var i = 13; i >= 0; i--) DateTime(today.year, today.month, today.day - i)];
    final perDay = <String, Set<String>>{};
    for (final c in cons) {
      perDay.putIfAbsent(ymd(c.shiftDate), () => {}).add(c.departmentId);
    }
    final values = [for (final d in days) perDay[ymd(d)]?.length ?? 0];
    final avg = (values.reduce((a, b) => a + b) / values.length).round();

    // Katkı sıralaması (30 gün)
    final byPerson = <String, int>{};
    for (final c in cons) {
      if (c.updatedBy.isEmpty) continue;
      byPerson[c.updatedBy] = (byPerson[c.updatedBy] ?? 0) + 1;
    }
    final top = byPerson.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    // Son 7 günde hiç girilmeyen bölümler
    final last7 = {for (final d in days.skip(7)) ymd(d)};
    final seen7 = cons.where((c) => last7.contains(ymd(c.shiftDate))).map((c) => c.departmentId).toSet();
    final never = deps.where((d) => !seen7.contains(d.id)).toList();

    // Nöbet türleri (30 gün)
    final byShift = <String, int>{};
    for (final c in cons) {
      byShift[c.shiftType] = (byShift[c.shiftType] ?? 0) + 1;
    }
    final shiftMax = byShift.values.fold<int>(0, (a, b) => a > b ? a : b);

    Widget panel(String title, String? note, Widget child) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionLabel(title, top: 24),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              decoration: BoxDecoration(color: cs.card, borderRadius: BorderRadius.circular(22)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
                if (note != null) Text(note, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14.5, height: 1.35)),
                child,
              ]),
            ),
          ],
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 2),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
        decoration: BoxDecoration(color: cs.card, borderRadius: BorderRadius.circular(22)),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          for (final cat in categories)
            Builder(builder: (_) {
              final all = deps.where((d) => d.category == cat).toList();
              final done = all.where((d) => filled.contains(d.id)).length;
              return RingStat(
                value: all.isEmpty ? 0 : done / all.length,
                color: categoryColor(cs, cat),
                label: cat,
                caption: '$done / ${all.length} bölüm',
              );
            }),
        ]),
      ),
      panel(
        'Son 14 gün',
        'Günde ortalama $avg bölümün nöbetçisi girildi.',
        BarChart(
          values: values,
          labels: [for (final d in days) '${d.day}'],
          highlight: values.length - 1,
          color: cs.primary,
          tooltip: (i) => '${DateFormat('d MMMM EEEE', 'tr_TR').format(days[i])}: ${values[i]} bölüm',
        ),
      ),
      panel(
        'En çok katkı yapanlar',
        top.isEmpty ? 'Son 30 günde kayıt yok.' : 'Son 30 günde girdikleri kayıt sayısı.',
        Column(children: [
          for (final (i, e) in top.take(5).indexed)
            MeterRow(
              leading: SizedBox(
                width: 22,
                child: Text('${i + 1}', style: TextStyle(fontFamily: wide, fontWeight: FontWeight.w700, color: cs.primary)),
              ),
              label: e.key,
              value: e.value,
              max: top.first.value,
              color: cs.primary,
            ),
        ]),
      ),
      panel(
        'Bir haftadır girilmeyenler',
        never.isEmpty
            ? 'Her bölüm son 7 günde en az bir kez girildi.'
            : '${never.length} bölüme son 7 günde hiç nöbetçi girilmedi.',
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final d in never.take(24)) _Tag(d.name),
          if (never.length > 24) _Tag('ve ${never.length - 24} bölüm daha'),
        ]),
      ),
      if (byShift.isNotEmpty)
        panel(
          'Nöbet türleri',
          'Son 30 gündeki kayıtların dağılımı.',
          Column(children: [
            for (final s in shiftTypes.where(byShift.containsKey))
              MeterRow(
                leading: ShiftWindow(s, width: 32),
                label: s,
                value: byShift[s]!,
                max: shiftMax,
                color: cs.primary,
              ),
          ]),
        ),
    ]);
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: cs.soft, borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: TextStyle(fontWeight: FontWeight.w600, color: cs.onSurface)),
    );
  }
}
