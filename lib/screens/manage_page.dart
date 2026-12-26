import 'package:flutter/material.dart';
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
import 'department_screen.dart';
import 'import_screen.dart';

/// "Giriş" sekmesi: konsültan ekleme / düzenleme. Girilen her bölümün penceresi yanar.
class ManagePage extends StatefulWidget {
  const ManagePage({super.key, required this.date, required this.onDate, required this.stale, required this.scroll});
  final DateTime date;
  final ValueChanged<DateTime> onDate;
  final ValueNotifier<DateTime?> stale;
  final ScrollController scroll;

  @override
  State<ManagePage> createState() => _ManagePageState();
}

class _ManagePageState extends State<ManagePage> with SingleTickerProviderStateMixin, EnterMotion {
  String _q = '';
  String _filter = 'all'; // all | missing | done
  bool _visible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = TabVisible.of(context);
    if (v && !_visible) playEnter(TabVisible.directionOf(context));
    _visible = v;
  }

  @override
  void didUpdateWidget(ManagePage old) {
    super.didUpdateWidget(old);
    if (!sameDay(old.date, widget.date)) playEnter(widget.date.isAfter(old.date) ? 1 : -1);
  }

  void _foldHeader() {
    final sky = SceneScope.of(context).camera.view.sky;
    if (widget.scroll.hasClients && widget.scroll.offset < sky) {
      widget.scroll.animateTo(sky, duration: const Duration(milliseconds: 320), curve: Curves.easeInOutCubicEmphasized);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DayData(
      date: widget.date,
      stale: widget.stale,
      builder: (context, deps, byDep, loaded) {
        List<Consultant> of(Department d) => byDep[d.id] ?? const [];
        final tree = buildTree(deps);
        final ordered = [
          for (final cat in categories)
            for (final n in tree)
              if (n.dep.category == cat) ...n.all,
        ];
        final missing = [for (final d in ordered) if (of(d).isEmpty) d];
        final done = deps.length - deps.where((d) => of(d).isEmpty).length;
        final error = DayError.of(context);

        bool keep(Department d) => switch (_filter) {
              'missing' => of(d).isEmpty,
              'done' => of(d).isNotEmpty,
              _ => true,
            };

        final items = <Widget Function()>[];
        for (final cat in categories) {
          final rows = <Widget Function(bool, bool)>[];
          for (final n in tree.where((n) => n.dep.category == cat)) {
            final parentHit = _q.isEmpty || norm(n.dep.name).contains(_q);
            final kids = [for (final k in n.children) if (keep(k) && (parentHit || norm(k.name).contains(_q))) k];
            if (!(keep(n.dep) && parentHit) && kids.isEmpty) continue;
            rows.add((f, l) => _DeptTile(dep: n.dep, list: of(n.dep), date: widget.date, first: f, last: l));
            for (final k in kids) {
              rows.add((f, l) => _DeptTile(dep: k, list: of(k), date: widget.date, first: f, last: l, parent: n.dep));
            }
          }
          if (rows.isEmpty) continue;
          items.add(() => SectionLabel('$cat bölümler'));
          for (final (i, r) in rows.indexed) {
            items.add(() => r(i == 0, i == rows.length - 1));
          }
        }
        Widget box(Widget w) => SliverToBoxAdapter(child: HeaderWidth(child: w));

        return CustomScrollView(
          controller: widget.scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SceneHeader(
              top: DayHead(
                title: loaded
                    ? CountText(done, format: (n) => '$n / ${deps.length} bölüm girildi')
                    : const Text('Konsültan girişi'),
                subtitle: '${DateFormat('d MMMM EEEE', 'tr_TR').format(widget.date)} nöbeti',
                date: widget.date,
                onDate: widget.onDate,
              ),
              bar: SearchField(
                  hint: 'Bölüm ara', onChanged: (v) => setState(() => _q = norm(v.trim())), onFocus: _foldHeader),
            ),
            if (_q.isEmpty)
              box(Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
                  if (loaded && missing.isNotEmpty)
                    KButton(
                      note: 'Sıradaki eksik bölüm',
                      label: missing.first.name,
                      start: true,
                      height: 64,
                      leading: const _PlusWindow(),
                      onTap: () =>
                          showConsultantForm(context, dep: missing.first, date: widget.date, queue: missing),
                    )
                  else if (loaded && deps.isNotEmpty)
                    const _AllLit(),
                  Row(spacing: 6, children: [
                    Expanded(
                      child: KButton(
                        label: 'Excel\'den yükle',
                        icon: Icons.table_view_rounded,
                        tone: KTone.tonal,
                        height: 50,
                        fontSize: 14.5,
                        onTap: deps.isEmpty
                            ? null
                            : () => Navigator.push(
                                context, MaterialPageRoute<void>(builder: (_) => ImportScreen(departments: deps))),
                      ),
                    ),
                    Expanded(
                      child: KButton(
                        label: 'Bölüm ekle',
                        icon: Icons.domain_add_rounded,
                        tone: KTone.tonal,
                        height: 50,
                        fontSize: 14.5,
                        onTap: deps.isEmpty ? null : () => _addDepartment(deps),
                      ),
                    ),
                  ]),
                ]),
              )),
            box(SegmentGroup<String>(
              items: [
                ('all', loaded ? 'Tümü ${deps.length}' : 'Tümü'),
                ('missing', loaded ? 'Eksik ${deps.length - done}' : 'Eksik'),
                ('done', loaded ? 'Girilen $done' : 'Girilen'),
              ],
              value: _filter,
              onChanged: (v) => setState(() => _filter = v),
            )),
            if (!loaded && error != null)
              SliverToBoxAdapter(child: ErrorView(error: error))
            else if (!loaded)
              box(const Padding(padding: EdgeInsets.only(top: 24), child: SkeletonRows()))
            else if (items.isEmpty)
              SliverToBoxAdapter(
                child: entering(EmptyState(
                  icon: _q.isNotEmpty
                      ? Icons.search_off_rounded
                      : _filter == 'missing'
                          ? Icons.check_rounded
                          : null,
                  title: _q.isNotEmpty
                      ? 'Bu adla bölüm yok'
                      : _filter == 'missing'
                          ? 'Eksik bölüm kalmadı'
                          : 'Henüz girilen bölüm yok',
                  text: _q.isNotEmpty ? 'Listede yoksa "Bölüm ekle" ile herkes için ekleyebilirsiniz.' : null,
                )),
              )
            else
              SliverList.builder(
                itemCount: items.length,
                itemBuilder: (_, i) => entering(HeaderWidth(child: items[i]())),
              ),
            SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 24)),
          ],
        );
      },
    );
  }

  Future<void> _addDepartment(List<Department> deps) async {
    final added = await showTray<String>(context, (_) => _NewDepartment(deps: deps));
    if (added != null && mounted) toast(context, '$added listeye eklendi.');
  }
}

/// Yanan küçük pencere içinde artı.
class _PlusWindow extends StatelessWidget {
  const _PlusWindow();
  @override
  Widget build(BuildContext context) => Container(
        width: 34,
        height: 40,
        decoration: BoxDecoration(color: lamp, borderRadius: BorderRadius.circular(10)),
        child: const Icon(Icons.add_rounded, color: lampInk, size: 26),
      );
}

class _AllLit extends StatelessWidget {
  const _AllLit();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(color: lamp, borderRadius: BorderRadius.circular(21)),
        child: const Row(spacing: 12, children: [
          Icon(Icons.check_rounded, color: lampInk),
          Expanded(
            child: Text('Bütün ışıklar yanıyor: eksik bölüm yok',
                style: TextStyle(color: lampInk, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ]),
      );
}

/// Bölüm satırı. Eksikse dokununca doğrudan ekleme formu, girilmişse bölüm sayfası açılır.
class _DeptTile extends StatelessWidget {
  const _DeptTile({
    required this.dep,
    required this.list,
    required this.date,
    required this.first,
    required this.last,
    this.parent,
  });
  final Department dep;
  final List<Consultant> list;
  final DateTime date;
  final bool first, last;
  final Department? parent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final has = list.isNotEmpty, sub = parent != null;
    final names = list.take(2).map((c) => c.name).join(', ');
    final status = !has ? 'Girilmedi' : '$names${list.length > 2 ? ' ve ${list.length - 2} kişi daha' : ''}';
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 2.5),
      child: Pressable(
        color: cs.card,
        radius: groupRadius(first: first, last: last),
        scale: 0.985,
        onTap: () => has
            ? DepartmentScreen.open(context, dep: dep, date: date, parentName: parent?.name)
            : showConsultantForm(context, dep: dep, date: date),
        child: Padding(
          padding: EdgeInsets.fromLTRB(sub ? 34 : 14, sub ? 9 : 12, 10, sub ? 9 : 12),
          child: Row(spacing: 14, children: [
            LampWindow(lit: has, width: sub ? 26 : 34),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                Text(dep.name,
                    style: TextStyle(
                        fontSize: sub ? 15 : 16.5, height: 1.25, fontWeight: sub ? FontWeight.w600 : FontWeight.w700)),
                Text(status,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, height: 1.3, color: cs.onSurfaceVariant)),
              ]),
            ),
            SizedBox(
              width: 40,
              height: 40,
              child: Icon(has ? Icons.chevron_right_rounded : Icons.add_circle_rounded,
                  color: has ? cs.onSurfaceVariant : cs.primary, size: has ? 25 : 28),
            ),
          ]),
        ),
      ),
    );
  }
}

class _NewDepartment extends StatefulWidget {
  const _NewDepartment({required this.deps});
  final List<Department> deps;
  @override
  State<_NewDepartment> createState() => _NewDepartmentState();
}

class _NewDepartmentState extends State<_NewDepartment> {
  final _name = TextEditingController();
  String _cat = 'Dahili';
  String? _parent;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.length < 3) return setState(() => _error = 'Bölümün adını yazın.');
    if (widget.deps.any((d) => norm(d.name) == norm(name))) {
      return setState(() => _error = '"$name" zaten listede.');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final parent = widget.deps.where((d) => d.id == _parent).firstOrNull;
      await Repo.instance.addDepartment(name, parent?.category ?? _cat, parentId: _parent);
      if (mounted) Navigator.pop(context, name);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = trError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mains = widget.deps.where((d) => !d.isSub).toList()..sort((a, b) => norm(a.name).compareTo(norm(b.name)));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        Text('Bölüm ekle', style: Theme.of(context).textTheme.titleLarge),
        Text('Listede olmayan bölüm ya da yan dal herkesin listesine eklenir.',
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: 'Bölüm ya da yan dal adı', errorText: _error),
        ),
        DropdownButtonFormField<String?>(
          initialValue: _parent,
          isExpanded: true,
          borderRadius: BorderRadius.circular(18),
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('Yok, ayrı bir ana bilim dalı')),
            for (final m in mains)
              DropdownMenuItem<String?>(value: m.id, child: Text(m.name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _parent = v),
          decoration: const InputDecoration(labelText: 'Bağlı olduğu ana bilim dalı'),
        ),
        if (_parent == null)
          SegmentGroup<String>(
            items: [for (final c in categories) (c, c)],
            value: _cat,
            onChanged: (v) => setState(() => _cat = v),
          ),
        const SizedBox(height: 2),
        KButton(label: 'Bölümü ekle', state: _busy ? KState.busy : KState.idle, onTap: _busy ? null : _save),
      ]),
    );
  }
}
