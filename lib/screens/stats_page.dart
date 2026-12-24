import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

/// "Pano" sekmesi: doluluk, son 14 gün, katkı sıralaması, sürekli eksik bölümler, nöbet türleri.
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  late final Stream<List<Department>> _deps = Repo.instance.departments();
  late Future<List<Consultant>> _range = _load();

  Future<List<Consultant>> _load() {
    final today = currentShiftDate();
    return Repo.instance.consultantsBetween(today.subtract(const Duration(days: 29)), today);
  }

  Future<void> _refresh() async {
    final f = _load();
    setState(() => _range = f);
    await f;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<Department>>(
        stream: _deps,
        builder: (context, d) {
          if (d.hasError) return ErrorView(error: d.error!);
          return FutureBuilder<List<Consultant>>(
            future: _range,
            builder: (context, r) {
              final ready = d.hasData && r.hasData;
              return RefreshIndicator(
                onRefresh: _refresh,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: PageHeader(
                        title: 'Pano',
                        subtitle: 'Son 30 günün özeti · aşağı çekerek yenileyin',
                        trailing: IconButton(
                          tooltip: 'Yenile',
                          onPressed: _refresh,
                          icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                        ),
                      ),
                    ),
                    if (r.hasError)
                      SliverToBoxAdapter(child: ErrorView(error: r.error!))
                    else if (!ready)
                      const SliverToBoxAdapter(child: SizedBox(height: 600, child: SkeletonList(count: 3)))
                    else
                      SliverToBoxAdapter(child: _Body(deps: d.data!, cons: r.data!)),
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

class _Body extends StatelessWidget {
  const _Body({required this.deps, required this.cons});
  final List<Department> deps;
  final List<Consultant> cons;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final today = currentShiftDate();
    final todayKey = ymd(today);

    // Bugün
    final todayDeps = cons.where((c) => ymd(c.shiftDate) == todayKey).map((c) => c.departmentId).toSet();
    final ratio = deps.isEmpty ? 0.0 : todayDeps.length / deps.length;

    // Son 14 gün: girilen bölüm sayısı
    final days = [for (var i = 13; i >= 0; i--) today.subtract(Duration(days: i))];
    final perDay = <String, Set<String>>{};
    for (final c in cons) {
      perDay.putIfAbsent(ymd(c.shiftDate), () => {}).add(c.departmentId);
    }
    final values = [for (final d in days) perDay[ymd(d)]?.length ?? 0];
    final avg = values.isEmpty ? 0 : (values.reduce((a, b) => a + b) / values.length).round();

    // Katkı sıralaması (30 gün)
    final byPerson = <String, int>{};
    for (final c in cons) {
      if (c.updatedBy.isEmpty) continue;
      byPerson[c.updatedBy] = (byPerson[c.updatedBy] ?? 0) + 1;
    }
    final top = byPerson.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    // Son 7 günde hiç girilmeyen bölümler
    final last7 = {for (var i = 0; i < 7; i++) ymd(today.subtract(Duration(days: i)))};
    final seen7 = cons.where((c) => last7.contains(ymd(c.shiftDate))).map((c) => c.departmentId).toSet();
    final never = deps.where((d) => !seen7.contains(d.id)).toList();

    // Nöbet türleri (30 gün)
    final byShift = <String, int>{};
    for (final c in cons) {
      byShift[c.shiftType] = (byShift[c.shiftType] ?? 0) + 1;
    }
    final shiftMax = byShift.values.fold<int>(0, (a, b) => a > b ? a : b);

    Widget panel(String title, String? sub, Widget child) => Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                if (sub != null) Text(sub, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
              ]),
              child,
            ]),
          ),
        );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
            // 1) Bugünkü doluluk
            panel(
              'Bugünkü doluluk',
              DateFormat('d MMMM EEEE', 'tr_TR').format(today),
              Column(spacing: 18, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 10, children: [
                  Text('${(ratio * 100).round()}%',
                      style: t.displaySmall?.copyWith(fontWeight: FontWeight.w700, color: cs.primary, height: 1)),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('${todayDeps.length} / ${deps.length} bölüm girildi',
                        style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)),
                  ),
                ]),
                Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                  for (final cat in categories)
                    Builder(builder: (_) {
                      final all = deps.where((d) => d.category == cat).toList();
                      final done = all.where((d) => todayDeps.contains(d.id)).length;
                      return RingStat(
                        value: all.isEmpty ? 0 : done / all.length,
                        color: categoryColor(cs, cat),
                        label: cat,
                        caption: '$done / ${all.length}',
                      );
                    }),
                ]),
              ]),
            ),

            // 2) Son 14 gün
            panel(
              'Son 14 gün',
              'Her gün kaç bölümün nöbetçisi girildi · ortalama $avg bölüm',
              BarChart(
                values: values,
                labels: [for (final d in days) '${d.day}'],
                highlight: values.length - 1,
                color: cs.primary,
                tooltip: (i) => '${DateFormat('d MMMM EEEE', 'tr_TR').format(days[i])}: ${values[i]} bölüm',
              ),
            ),

            // 3) Katkı sıralaması
            panel(
              'En çok katkı yapanlar',
              'Son 30 günde girilen kayıt sayısı',
              top.isEmpty
                  ? Text('Henüz kayıt yok.', style: TextStyle(color: cs.onSurfaceVariant))
                  : Column(children: [
                      for (var i = 0; i < top.length && i < 5; i++)
                        MeterRow(
                          leading: SizedBox(
                            width: 24,
                            child: Text('${i + 1}.',
                                style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
                          ),
                          label: top[i].key,
                          value: top[i].value,
                          max: top.first.value,
                          color: cs.primary,
                          valueLabel: '${top[i].value} kayıt',
                        ),
                    ]),
            ),

            // 4) Sürekli eksik bölümler
            panel(
              'Son 7 günde hiç girilmeyen bölümler',
              never.isEmpty ? 'Her bölüm en az bir kez girildi.' : '${never.length} bölüm · ekibe hatırlatın',
              never.isEmpty
                  ? Row(spacing: 8, children: [
                      const Icon(Icons.verified_rounded, color: callGreen),
                      Text('Eksik bölüm yok', style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurface)),
                    ])
                  : Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final d in never.take(24))
                        Chip(
                          label: Text(d.name),
                        ),
                      if (never.length > 24) Chip(label: Text('+${never.length - 24} bölüm daha')),
                    ]),
            ),

            // 5) Nöbet türleri
            if (byShift.isNotEmpty)
              panel(
                'Nöbet türleri',
                'Son 30 gündeki kayıtların dağılımı',
                Column(children: [
                  for (final s in shiftTypes.where(byShift.containsKey))
                    MeterRow(
                      leading: SizedBox(width: 108, child: Align(alignment: Alignment.centerLeft, child: ShiftPill(s))),
                      label: '',
                      value: byShift[s]!,
                      max: shiftMax,
                      color: cs.tertiary,
                      valueLabel: '${byShift[s]} kayıt',
                    ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
