import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/favorites.dart';
import '../data/models.dart';
import '../services/widget_sync.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/scene.dart';

/// "Güncel" sekmesi: yalnızca görüntüleme. Nöbetçi konsültanlar bölüm bölüm.
/// Yıldızlanan bölümler en üstte "Sık baktıklarım" olarak durur.
class BoardPage extends StatefulWidget {
  const BoardPage({super.key, required this.date, required this.onDate, required this.stale, required this.scroll});
  final DateTime date;
  final ValueChanged<DateTime> onDate;
  final ValueNotifier<DateTime?> stale;
  final ScrollController scroll;

  @override
  State<BoardPage> createState() => _BoardPageState();
}

/// Bir bölümün ekranda görünecek hali.
typedef _Block = ({Department dep, List<Consultant> own, bool showOwn, List<(Department, List<Consultant>)> subs});

class _BoardPageState extends State<BoardPage> with SingleTickerProviderStateMixin, EnterMotion {
  String _q = '';
  String _cat = 'Tümü';
  bool _showEmpty = false;
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = TabVisible.of(context);
    if (v && !_visible) playEnter(TabVisible.directionOf(context));
    _visible = v;
  }

  @override
  void didUpdateWidget(BoardPage old) {
    super.didUpdateWidget(old);
    if (!sameDay(old.date, widget.date)) playEnter(widget.date.isAfter(old.date) ? 1 : -1);
  }

  /// Klavye açılınca sonuçlara yer kalsın: başlık arama çubuğuna kadar kapanır.
  void _foldHeader() {
    final sky = SceneScope.of(context).camera.view.sky;
    if (widget.scroll.hasClients && widget.scroll.offset < sky) {
      widget.scroll.animateTo(sky, duration: const Duration(milliseconds: 320), curve: Curves.easeInOutCubicEmphasized);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<Set<String>>(
      valueListenable: favorites,
      builder: (context, favs, _) => DayData(
        date: widget.date,
        stale: widget.stale,
        builder: (context, deps, byDep, loaded) {
          List<Consultant> of(Department d) => byDep[d.id] ?? const [];
          bool match(Department d) =>
              _q.isEmpty || norm(d.name).contains(_q) || of(d).any((c) => norm(c.name).contains(_q));

          final pinned = <_Block>[];
          final rest = <_Block>[];
          final empty = <Department>[];
          for (final n in buildTree(deps)) {
            if (_cat != 'Tümü' && n.dep.category != _cat) continue;
            final parentHit = _q.isNotEmpty && norm(n.dep.name).contains(_q);
            final fav = favs.contains(n.dep.id);
            final showOwn = (of(n.dep).isNotEmpty || fav) && (parentHit || match(n.dep));
            final kids = [
              for (final k in n.children)
                if ((of(k).isNotEmpty || favs.contains(k.id)) && (parentHit || match(k))) (k, of(k)),
            ];
            if (showOwn || kids.isNotEmpty) {
              final b = (dep: n.dep, own: of(n.dep), showOwn: showOwn, subs: kids);
              (fav || kids.any((k) => favs.contains(k.$1.id)) ? pinned : rest).add(b);
            }
            for (final d in n.all) {
              if (of(d).isEmpty && !favs.contains(d.id) && (parentHit || match(d))) empty.add(d);
            }
          }
          if (loaded && sameDay(widget.date, currentShiftDate())) {
            WidgetsBinding.instance.addPostFrameCallback((_) => WidgetSync.update(widget.date, deps, byDep));
          }
          final filled = deps.where((d) => of(d).isNotEmpty).length;
          final people = byDep.values.fold<int>(0, (a, l) => a + l.length);
          final last = byDep.values
              .expand((l) => l)
              .map((c) => c.updatedAt)
              .whereType<DateTime>()
              .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
          final error = DayError.of(context);
          final today = currentShiftDate();
          final current = sameDay(widget.date, today);

          Widget group(_Block b) => entering(HeaderWidth(child: _DeptGroup(block: b, favs: favs)));
          Widget box(Widget w) => SliverToBoxAdapter(child: HeaderWidth(child: w));

          return CustomScrollView(
            controller: widget.scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SceneHeader(
                top: DayHead(
                  title: Text(DateFormat('d MMMM EEEE', 'tr_TR').format(widget.date)),
                  subtitle: current
                      ? handoverText()
                      : sameDay(widget.date, today.subtract(const Duration(days: 1)))
                          ? 'Dünkü nöbet, tamamlandı'
                          : sameDay(widget.date, today.add(const Duration(days: 1)))
                              ? 'Yarınki nöbet'
                              : widget.date.isBefore(today)
                                  ? 'Geçmiş nöbet'
                                  : 'İleri tarihli nöbet',
                  date: widget.date,
                  onDate: widget.onDate,
                ),
                bar: SearchField(
                  hint: 'Bölüm veya hekim ara',
                  onChanged: (v) => setState(() => _q = norm(v.trim())),
                  onFocus: _foldHeader,
                ),
              ),
              box(Padding(
                padding: const EdgeInsets.only(top: 2),
                child: SegmentGroup<String>(
                  items: const [('Tümü', 'Tümü'), ('Dahili', 'Dahili'), ('Cerrahi', 'Cerrahi'), ('Destek', 'Destek')],
                  value: _cat,
                  onChanged: (v) => setState(() => _cat = v),
                ),
              )),
              if (!loaded && error != null)
                SliverToBoxAdapter(child: ErrorView(error: error))
              else if (!loaded)
                box(const Padding(padding: EdgeInsets.only(top: 24), child: SkeletonRows()))
              else ...[
                if (people > 0 && _q.isEmpty && _cat == 'Tümü')
                  box(Padding(
                    padding: const EdgeInsets.fromLTRB(6, 14, 6, 0),
                    child: CountText(
                      people,
                      format: (n) => '$filled bölümde $n hekim nöbette'
                          '${last == null ? '' : ', son giriş ${DateFormat(sameDay(last, clock()) ? 'HH:mm' : 'd MMM HH:mm', 'tr_TR').format(last)}'}',
                      style: TextStyle(fontSize: 14.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
                    ),
                  )),
                if (pinned.isNotEmpty) ...[
                  box(_Divider('Sık baktıklarım', icon: Icons.star_rounded, color: cs.star)),
                  SliverList.builder(itemCount: pinned.length, itemBuilder: (_, i) => group(pinned[i])),
                  if (rest.isNotEmpty) box(const _Divider('Diğer nöbetçiler')),
                ],
                if (rest.isEmpty && pinned.isEmpty)
                  SliverToBoxAdapter(
                    child: entering(EmptyState(
                      icon: _q.isEmpty ? null : Icons.search_off_rounded,
                      title: _q.isNotEmpty
                          ? 'Eşleşen nöbetçi yok'
                          : _cat == 'Tümü'
                              ? 'Bu nöbete henüz kimse girilmedi'
                              : '$_cat bölümlerine henüz kimse girilmedi',
                      text: _q.isNotEmpty
                          ? empty.isEmpty
                              ? 'Bölümün ya da hekimin adını farklı yazmayı deneyin.'
                              : '${empty.first.name} listede var ama bu nöbet için kimse girilmemiş.'
                          : 'Konsültanlar Giriş sekmesinden eklenir, burada hemen görünür.',
                    )),
                  ),
                SliverList.builder(itemCount: rest.length, itemBuilder: (_, i) => group(rest[i])),
                if (favs.isEmpty && rest.isNotEmpty)
                  box(Padding(
                    padding: const EdgeInsets.fromLTRB(6, 18, 6, 0),
                    child: Row(spacing: 8, children: [
                      Icon(Icons.star_outline_rounded, size: 20, color: cs.onSurfaceVariant),
                      Expanded(
                        child: Text('Yıldızına dokunduğunuz bölüm en üste sabitlenir.',
                            style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant)),
                      ),
                    ]),
                  )),
                if (empty.isNotEmpty && (rest.isNotEmpty || pinned.isNotEmpty || _q.isNotEmpty))
                  box(Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                      GroupTile(
                        icon: const LampWindow(lit: false, width: 26),
                        title: 'Girilmemiş ${empty.length} bölüm',
                        subtitle: _showEmpty ? null : 'Adlarını görmek için dokunun',
                        trailing: SpringBuilder(
                          target: _showEmpty ? 0.5 : 0,
                          builder: (_, t, child) => Transform.rotate(angle: t * 6.2832, child: child),
                          child: Icon(Icons.expand_more_rounded, color: cs.onSurfaceVariant),
                        ),
                        onTap: () => setState(() => _showEmpty = !_showEmpty),
                      ),
                      AnimatedSize(
                        duration: calmMotion ? Duration.zero : const Duration(milliseconds: 320),
                        curve: Curves.easeInOutCubicEmphasized,
                        alignment: Alignment.topLeft,
                        child: !_showEmpty
                            ? const SizedBox(width: double.infinity)
                            : Wrap(spacing: 6, runSpacing: 6, children: [
                                for (final d in empty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration:
                                        BoxDecoration(color: cs.soft, borderRadius: BorderRadius.circular(12)),
                                    child: Text(d.name,
                                        style: TextStyle(fontWeight: FontWeight.w600, color: cs.onSurface)),
                                  ),
                              ]),
                      ),
                    ]),
                  )),
              ],
              SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 24)),
            ],
          );
        },
      ),
    );
  }
}

/// "Sık baktıklarım" ile diğerlerini ayıran ince başlık.
class _Divider extends StatelessWidget {
  const _Divider(this.text, {this.icon, this.color});
  final String text;
  final IconData? icon;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 22, 6, 0),
      child: Row(spacing: 8, children: [
        if (icon != null) Icon(icon, size: 19, color: color),
        Text(text, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
        Expanded(child: Divider(color: cs.outlineVariant)),
      ]),
    );
  }
}

/// Bir bölüm: adı, sabitleme yıldızı, altında bağlı satırlar halinde nöbetçileri ve yan dalları.
class _DeptGroup extends StatelessWidget {
  const _DeptGroup({required this.block, required this.favs});
  final _Block block;
  final Set<String> favs;

  @override
  Widget build(BuildContext context) {
    final b = block;
    final rows = <Widget Function(bool first, bool last)>[];
    for (final c in b.own) {
      if (b.showOwn) rows.add((f, l) => ConsultantRow(c: c, first: f, last: l, department: b.dep.name));
    }
    if (b.own.isEmpty && b.subs.isEmpty) rows.add((f, l) => _MissingRow(first: f, last: l));
    for (final (sub, list) in b.subs) {
      final on = favs.contains(sub.id);
      if (list.isEmpty) {
        rows.add((f, l) => _MissingRow(first: f, last: l, sub: sub.name, onStar: StarButton.toggle(sub.id)));
      }
      for (final (i, c) in list.indexed) {
        rows.add((f, l) => ConsultantRow(
              c: c,
              first: f,
              last: l,
              department: '${sub.name}, ${b.dep.name}',
              sub: i == 0 ? sub.name : null,
              starred: on,
              onStar: StarButton.toggle(sub.id),
            ));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 12, 0, 2),
        child: Row(children: [
          Expanded(
            child: Semantics(
                header: true, child: Text(b.dep.name, style: Theme.of(context).textTheme.titleMedium)),
          ),
          StarButton(name: b.dep.name, on: favs.contains(b.dep.id), onTap: StarButton.toggle(b.dep.id)),
        ]),
      ),
      for (final (i, r) in rows.indexed) r(i == 0, i == rows.length - 1),
    ]);
  }
}

/// Sabitlenmiş ama o gün girilmemiş bölüm: sönük pencere.
class _MissingRow extends StatelessWidget {
  const _MissingRow({required this.first, required this.last, this.sub, this.onStar});
  final bool first, last;
  final String? sub;
  final VoidCallback? onStar;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: EdgeInsets.only(bottom: last ? 0 : 2.5),
      decoration: BoxDecoration(color: cs.card, borderRadius: groupRadius(first: first, last: last)),
      child: Material(
        type: MaterialType.transparency,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (sub != null) SubLabel(sub!, starred: true, onStar: onStar),
          Padding(
            padding: EdgeInsets.fromLTRB(12, sub == null ? 12 : 2, 12, 12),
            child: Row(spacing: 12, children: [
              const LampWindow(lit: false, width: 42),
              Expanded(
                child: Text('Bu nöbete kimse girilmemiş',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
