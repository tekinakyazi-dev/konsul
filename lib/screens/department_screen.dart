import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';
import '../widgets/consultant_form.dart';
import '../widgets/motion.dart';
import '../widgets/scene.dart';

/// Bir bölümün nöbetçilerini ekleme / düzenleme / silme sayfası.
/// Başlıkta bölümün kendi penceresi durur: konsültan girilince yanar.
class DepartmentScreen extends StatefulWidget {
  const DepartmentScreen({super.key, required this.dep, required this.initialDate, this.parentName});
  final Department dep;
  final DateTime initialDate;
  final String? parentName;

  /// Dokunulan satırdan büyüyerek açılır, kamera bölümün penceresine yaklaşır.
  static Future<void> open(BuildContext tile, {required Department dep, required DateTime date, String? parentName}) async {
    final scene = SceneScope.of(tile);
    scene.camera.go(SceneView.window(MediaQuery.sizeOf(tile), sceneHour(date), scene.lights, dep.id));
    await Navigator.push(
      tile,
      ExpandRoute<void>(
        from: ExpandRoute.rectOf(tile),
        color: Theme.of(tile).colorScheme.card,
        builder: (_) => DepartmentScreen(dep: dep, initialDate: date, parentName: parentName),
      ),
    );
    scene.camera.goHome();
  }

  @override
  State<DepartmentScreen> createState() => _DepartmentScreenState();
}

class _DepartmentScreenState extends State<DepartmentScreen> with SingleTickerProviderStateMixin, EnterMotion {
  late DateTime _date = widget.initialDate;
  final _stale = ValueNotifier<DateTime?>(null);
  late Stream<List<Consultant>> _stream = _open(_date);
  Size? _aimedFor;

  Stream<List<Consultant>> _open(DateTime day) => Repo.instance.consultantsForDate(day, onStale: (at) {
        if (mounted && sameDay(day, _date)) _stale.value = at;
      });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    if (size.isEmpty || size == _aimedFor) return;
    final first = _aimedFor == null;
    _aimedFor = size;
    final cam = SceneScope.of(context).camera;
    if (first && !cam.moving) cam.prime(_view());
    if (!first) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? cam.jump(_view()) : null);
  }

  SceneView _view() =>
      SceneView.window(MediaQuery.sizeOf(context), sceneHour(_date), SceneScope.of(context).lights, widget.dep.id);

  @override
  void dispose() {
    _stale.dispose();
    super.dispose();
  }

  void _setDate(DateTime d) {
    playEnter(d.isAfter(_date) ? 1 : -1);
    setState(() {
      _date = d;
      _stale.value = null;
      _stream = _open(d);
    });
    SceneScope.of(context).camera.go(_view());
  }

  void _add() => showConsultantForm(context, dep: widget.dep, date: _date);

  /// Kayıtların sabitlendiği son gün; liste değişince yeniden okunur.
  Map<String, DateTime> _until = const {};
  String _sig = '';

  Future<void> _loadPins(List<Consultant> list) async {
    final sig = [for (final c in list) '${c.id}${c.name}${c.shiftType}${c.updatedAt}'].join('|');
    if (sig == _sig) return;
    _sig = sig;
    try {
      final all = await Future.wait(list.map(Repo.instance.seriesOf));
      if (!mounted || sig != _sig) return;
      setState(() => _until = {for (final s in all) if (s.length > 2) s.first.id!: s.last.shiftDate});
    } catch (_) {
      _sig = ''; // bağlantı gelince yeniden denenir
    }
  }

  Future<void> _edit(Consultant c) async {
    var series = [c];
    try {
      series = await Repo.instance.seriesOf(c);
    } catch (_) {
      // Seri okunamazsa yalnızca bu gün düzenlenir.
    }
    if (mounted) await showConsultantForm(context, dep: widget.dep, date: c.shiftDate, existing: c, series: series);
    _sig = '';
  }

  Future<void> _delete(Consultant c) async {
    HapticFeedback.mediumImpact();
    try {
      var gone = await Repo.instance.seriesOf(c);
      if (!mounted) return;
      if (gone.length > 1) {
        final whole = await _askSeries(c, gone);
        if (whole == null) return;
        if (!whole) gone = [c];
      }
      await Repo.instance.deleteMany([for (final x in gone) x.id!]);
      _sig = '';
      if (!mounted) return;
      final what = gone.length > 1 ? '${c.name}, ${gone.length} günden silindi' : '${c.name} silindi';
      toast(context, what, action: 'Geri al', onAction: () async {
        try {
          await Repo.instance.insertMany([for (final x in gone) x.on(x.shiftDate)]);
        } catch (e) {
          if (mounted) toast(context, trError(e));
        }
      });
    } catch (e) {
      if (mounted) toast(context, trError(e));
    }
  }

  /// true: bu ve sonraki günler, false: yalnızca bu gün, null: vazgeçildi.
  Future<bool?> _askSeries(Consultant c, List<Consultant> series) => showTray<bool>(
        context,
        (ctx) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Text('${c.name} sonraki günlere de girilmiş', style: Theme.of(ctx).textTheme.titleLarge),
                Text('Son gün: ${DateFormat('d MMMM y EEEE', 'tr_TR').format(series.last.shiftDate)}',
                    style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                KButton(label: 'Yalnızca bu günden sil', tone: KTone.tonal, onTap: () => Navigator.pop(ctx, false)),
                KButton(
                    label: 'Bu ve sonraki ${series.length - 1} günden sil',
                    tone: KTone.danger,
                    onTap: () => Navigator.pop(ctx, true)),
                KButton(label: 'Vazgeç', tone: KTone.tonal, onTap: () => Navigator.pop(ctx)),
              ]),
        ),
      );

  Future<void> _copyPrev() async {
    try {
      final n = await Repo.instance.copyFromPreviousDay(widget.dep.id, _date);
      if (!mounted) return;
      toast(context, n == 0 ? 'Dünkü listeden eklenecek kimse yok.' : '$n konsültan dünkü listeden eklendi.');
    } catch (e) {
      if (mounted) toast(context, trError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final scene = SceneScope.of(context);
    return Scaffold(
      body: StreamBuilder<List<Consultant>>(
        key: ValueKey(_date),
        stream: _stream,
        builder: (context, snap) {
          final all = snap.data;
          final list = (all ?? const <Consultant>[]).where((c) => c.departmentId == widget.dep.id).toList()
            ..sort((a, b) => shiftTypes.indexOf(a.shiftType).compareTo(shiftTypes.indexOf(b.shiftType)));
          if (all != null && (ModalRoute.isCurrentOf(context) ?? true)) {
            final lit = {for (final c in all) c.departmentId};
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              scene.lights.relight(lit);
              _loadPins(list);
            });
          }
          return Column(children: [
            Expanded(
              child: CustomScrollView(slivers: [
                SceneHeader(
                  focusId: widget.dep.id,
                  top: _Head(name: widget.dep.name, parent: widget.parentName),
                  bar: DayStepper(date: _date, onChanged: _setDate),
                ),
                if (snap.hasError && all == null)
                  SliverToBoxAdapter(child: ErrorView(error: snap.error!))
                else if (all == null)
                  const SliverToBoxAdapter(
                      child: HeaderWidth(child: Padding(padding: EdgeInsets.only(top: 14), child: SkeletonRows(count: 2))))
                else if (list.isEmpty)
                  SliverToBoxAdapter(
                    child: entering(EmptyState(
                      title: 'Bu nöbete kimse girilmemiş',
                      text: 'Nöbetçiyi biliyorsanız ekleyin, herkesin ekranında hemen görünür.',
                      action: SizedBox(
                        width: 240,
                        child: KButton(
                            label: 'Dünkü listeyi ekle',
                            icon: Icons.copy_all_rounded,
                            tone: KTone.tonal,
                            height: 50,
                            onTap: _copyPrev),
                      ),
                    )),
                  )
                else
                  SliverToBoxAdapter(
                    child: entering(HeaderWidth(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(0, 14, 0, 24),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          for (final (i, c) in list.indexed)
                            ConsultantRow(
                              key: ValueKey(c.id),
                              c: c,
                              first: i == 0,
                              last: i == list.length - 1,
                              showMeta: true,
                              pinnedUntil: _until[c.id],
                              onTap: () => _edit(c),
                              trailing: IconTile(
                                  icon: Icons.delete_rounded,
                                  label: '${c.name} sil',
                                  ink: cs.error,
                                  iconSize: 23,
                                  onTap: () => _delete(c)),
                            ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(6, 12, 6, 2),
                            child: Text('Bilgileri düzeltmek için satıra dokunun.',
                                style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant)),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: _copyPrev,
                              icon: const Icon(Icons.copy_all_rounded),
                              label: const Text('Dünkü listeyi de ekle'),
                            ),
                          ),
                        ]),
                      ),
                    )),
                  ),
              ]),
            ),
            StaleBanner(stale: _stale),
            SafeArea(
              top: false,
              child: HeaderWidth(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12, top: 4),
                  child: KButton(
                    label: list.isEmpty ? 'Konsültan ekle' : 'Bir konsültan daha ekle',
                    icon: Icons.person_add_alt_1_rounded,
                    height: 58,
                    onTap: _add,
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.name, required this.parent});
  final String name;
  final String? parent;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => Padding(
          padding: EdgeInsets.fromLTRB(0, 8, c.maxWidth * 0.3, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(
              icon: Icons.arrow_back_rounded,
              label: 'Geri',
              color: Colors.white.withValues(alpha: 0.16),
              ink: Colors.white,
              onTap: () => Navigator.maybePop(context),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: c.maxWidth * 0.68,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                    Text(name,
                        style: const TextStyle(
                            fontFamily: wide,
                            fontSize: 24,
                            height: 1.2,
                            letterSpacing: -0.3,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                    HeadNote(parent == null ? 'Konsültan girişi' : '$parent yan dalı'),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      );
}

/// Yer çizgisindeki gün seçici.
class DayStepper extends StatelessWidget {
  const DayStepper({super.key, required this.date, required this.onChanged});
  final DateTime date;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final today = currentShiftDate();
    final diff = DateTime.utc(date.year, date.month, date.day)
        .difference(DateTime.utc(today.year, today.month, today.day))
        .inDays;
    final day = DateFormat(diff.abs() > 1 ? 'd MMMM EEEE' : 'd MMMM', 'tr_TR').format(date);
    final label = switch (diff) { 0 => 'Bugün, $day', 1 => 'Yarın, $day', -1 => 'Dün, $day', _ => day };
    final glass = Colors.white.withValues(alpha: 0.14);
    void go(int d) {
      HapticFeedback.selectionClick();
      onChanged(DateTime(date.year, date.month, date.day + d));
    }

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Row(spacing: 4, children: [
        IconTile(
            icon: Icons.chevron_left_rounded,
            label: 'Önceki gün',
            size: 52,
            color: glass,
            ink: Colors.white,
            onTap: () => go(-1)),
        Expanded(
          child: Pressable(
            color: glass,
            ink: Colors.white,
            onTap: () async {
              final d = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime(2024),
                  lastDate: today.add(const Duration(days: 365)));
              if (d != null) onChanged(d);
            },
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ),
        IconTile(
            icon: Icons.chevron_right_rounded,
            label: 'Sonraki gün',
            size: 52,
            color: glass,
            ink: Colors.white,
            onTap: () => go(1)),
      ]),
    );
  }
}
