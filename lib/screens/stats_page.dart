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
                      child: GradientHeader(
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

    Widget panel(String title, String? sub, Widget child, {int i = 0}) => FadeSlideIn(
          index: i,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  if (sub != null) Text(sub, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                ]),
                child,
              ]),
            ),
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
                      style: t.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: cs.primary, height: 1)),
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
              i: 1,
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
                          leading: _Medal(rank: i + 1, name: top[i].key),
                          label: top[i].key,
                          value: top[i].value,
                          max: top.first.value,
                          color: cs.primary,
                          valueLabel: '${top[i].value} kayıt',
                        ),
                    ]),
              i: 2,
            ),

            // 4) Sürekli eksik bölümler
            panel(
              'Son 7 günde hiç girilmeyen bölümler',
              never.isEmpty ? 'Harika: her bölüm en az bir kez girildi.' : '${never.length} bölüm · ekibe hatırlatın',
              never.isEmpty
                  ? Row(spacing: 8, children: [
                      const Icon(Icons.verified_rounded, color: callGreen),
                      Text('Eksik bölüm yok', style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurface)),
                    ])
                  : Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final d in never.take(24))
                        Chip(
                          avatar: Icon(Icons.error_outline_rounded, size: 16, color: cs.error),
                          label: Text(d.name),
                        ),
                      if (never.length > 24) Chip(label: Text('+${never.length - 24} bölüm daha')),
                    ]),
              i: 3,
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
                i: 4,
              ),
          ]),
        ),
      ),
    );
  }
}

class _Medal extends StatelessWidget {
  const _Medal({required this.rank, required this.name});
  final int rank;
  final String name;
  @override
  Widget build(BuildContext context) {
    final medal = switch (rank) {
      1 => const Color(0xFFF5B301),
      2 => const Color(0xFF9CA3AF),
      3 => const Color(0xFFCD7F32),
      _ => null,
    };
    return Stack(clipBehavior: Clip.none, children: [
      PersonAvatar(name: _plain(name), size: 40),
      Positioned(
        right: -4,
        bottom: -4,
        child: Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: medal ?? Theme.of(context).colorScheme.surfaceContainerHighest,
            shape: BoxShape.circle,
            border: Border.all(color: Theme.of(context).colorScheme.surfaceContainerHigh, width: 2),
          ),
          child: Text('$rank',
              style: TextStyle(
                  fontSize: 10, fontWeight: FontWeight.w800, color: medal == null ? null : Colors.white)),
        ),
      ),
    ]);
  }
}

const _titleWords = {'Asistan', 'Pratisyen', 'İntörn', 'Uzm.', 'Dr.', 'Öğr.', 'Üyesi', 'Doç.', 'Prof.', 'Hemşire', 'Diğer'};
String _plain(String n) => n.split(' ').where((w) => !_titleWords.contains(w)).join(' ');
