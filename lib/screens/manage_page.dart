import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/common.dart';
import '../widgets/date_bar.dart';
import 'department_screen.dart';
import 'import_screen.dart';

/// "Giriş" sekmesi: konsültan ekleme / düzenleme. Hangi bölümün eksik olduğunu gösterir.
class ManagePage extends StatefulWidget {
  const ManagePage({super.key, required this.date, required this.onDate});
  final DateTime date;
  final ValueChanged<DateTime> onDate;

  @override
  State<ManagePage> createState() => _ManagePageState();
}

class _ManagePageState extends State<ManagePage> {
  String _q = '';
  String _filter = 'all'; // missing | all | done
  List<Department> _lastDeps = const [];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addDepartment(context, _lastDeps),
        icon: const Icon(Icons.add_business_rounded),
        label: const Text('Eksik bölüm ekle'),
      ),
      body: DayData(
        date: widget.date,
        builder: (context, deps, byDep) {
          _lastDeps = deps;
          final done = deps.where((d) => (byDep[d.id] ?? []).isNotEmpty).length;
          final ratio = deps.isEmpty ? 0.0 : done / deps.length;
          bool keep(Department d) {
            final has = (byDep[d.id] ?? []).isNotEmpty;
            if (_filter == 'missing' && has) return false;
            if (_filter == 'done' && !has) return false;
            return true;
          }

          final tree = buildTree(deps);
          final items = <Widget>[];
          for (final cat in categories) {
            final tiles = <Widget>[];
            for (final n in tree.where((n) => n.dep.category == cat)) {
              final parentHit = _q.isEmpty || norm(n.dep.name).contains(_q);
              final kids = n.children.where((k) => keep(k) && (parentHit || norm(k.name).contains(_q))).toList();
              final showParent = (keep(n.dep) && parentHit) || kids.isNotEmpty;
              if (!showParent) continue;
              if (tiles.isNotEmpty) tiles.add(const Divider(height: 1));
              tiles.add(_DeptTile(
                dep: n.dep,
                count: (byDep[n.dep.id] ?? []).length,
                date: widget.date,
                subCount: n.children.length,
              ));
              for (final k in kids) {
                tiles.add(_DeptTile(dep: k, count: (byDep[k.id] ?? []).length, date: widget.date, parent: n.dep));
              }
            }
            if (tiles.isEmpty) continue;
            items.add(SectionLabel('$cat bölümler', color: categoryColor(cs, cat)));
            items.add(Card(clipBehavior: Clip.antiAlias, child: Column(children: tiles)));
          }

          return CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: GradientHeader(
                title: 'Konsültan girişi',
                subtitle: 'Bölüm seçip nöbetçiyi ekleyin; herkes anında görür',
                trailing: SizedBox(
                  width: 64,
                  height: 64,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: ratio,
                        strokeWidth: 6,
                        color: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Text('${(ratio * 100).round()}%',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  ]),
                ),
                children: [
                  DateBar(date: widget.date, onChanged: widget.onDate, onDark: true),
                  HeaderSearch(hint: 'Bölüm ara', onChanged: (v) => setState(() => _q = norm(v.trim()))),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                      OutlinedButton.icon(
                        onPressed: () => Navigator.push(
                            context, MaterialPageRoute(builder: (_) => ImportScreen(departments: deps))),
                        icon: const Icon(Icons.table_view_rounded),
                        label: const Text('Excel\'den toplu yükle'),
                      ),
                      SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: 'all', label: Text('Tümü (${deps.length})')),
                        ButtonSegment(value: 'missing', label: Text('Eksik (${deps.length - done})')),
                        ButtonSegment(value: 'done', label: Text('Girilen ($done)')),
                      ],
                      selected: {_filter},
                      onSelectionChanged: (s) => setState(() => _filter = s.first),
                    ),
                    ]),
                  ),
                ),
              ),
            ),
            if (items.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: _filter == 'missing' ? Icons.verified_rounded : Icons.search_off_rounded,
                  title: _filter == 'missing' ? 'Tüm bölümler girilmiş' : 'Sonuç yok',
                  text: _filter == 'missing' ? 'Bu nöbet günü için eksik bölüm kalmadı.' : null,
                ),
              ),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Future<void> _addDepartment(BuildContext context, List<Department> deps) async {
    final ctrl = TextEditingController();
    String cat = 'Dahili';
    String? parentId;
    final mains = deps.where((d) => !d.isSub).toList()..sort((a, b) => a.name.compareTo(b.name));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Eksik bölüm ekle'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
              const Text('Listede olmayan bir bölüm veya yan dal varsa ekleyin. Herkesin listesine eklenir.'),
              TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Bölüm / yan dal adı')),
              DropdownButtonFormField<String?>(
                initialValue: parentId,
                isExpanded: true,
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Yok – ayrı ana bilim dalı')),
                  for (final m in mains)
                    DropdownMenuItem<String?>(value: m.id, child: Text(m.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setS(() => parentId = v),
                decoration: const InputDecoration(labelText: 'Bağlı olduğu ana bilim dalı'),
              ),
              if (parentId == null)
                DropdownButtonFormField<String>(
                  initialValue: cat,
                  items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) => setS(() => cat = v!),
                  decoration: const InputDecoration(labelText: 'Grup'),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ekle')),
          ],
        ),
      ),
    );
    if (ok == true && ctrl.text.trim().length > 2) {
      final parent = deps.where((d) => d.id == parentId).firstOrNull;
      try {
        await Repo.instance.addDepartment(ctrl.text, parent?.category ?? cat, parentId: parentId);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('"${ctrl.text.trim()}" eklendi')));
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Bu bölüm zaten listede olabilir.')));
        }
      }
    }
  }
}

class _DeptTile extends StatelessWidget {
  const _DeptTile({required this.dep, required this.count, required this.date, this.parent, this.subCount = 0});
  final Department dep;
  final int count;
  final DateTime date;
  final Department? parent;
  final int subCount;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final has = count > 0;
    final sub = parent != null;
    final status = has ? '$count konsültan girildi' : 'Henüz girilmedi';
    return ListTile(
      dense: sub,
      contentPadding: EdgeInsets.fromLTRB(sub ? 34 : 14, sub ? 0 : 4, 14, sub ? 0 : 4),
      leading: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
        if (sub) Icon(Icons.subdirectory_arrow_right_rounded, size: 18, color: cs.outline),
        Container(
          width: sub ? 30 : 38,
          height: sub ? 30 : 38,
          decoration: BoxDecoration(
            color: has ? const Color(0xFF16A34A).withValues(alpha: 0.14) : cs.errorContainer.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(sub ? 9 : 12),
          ),
          child: Icon(has ? Icons.check_rounded : Icons.priority_high_rounded,
              color: has ? const Color(0xFF16A34A) : cs.error, size: sub ? 18 : 22),
        ),
      ]),
      title: Text(dep.name,
          style: TextStyle(fontWeight: sub ? FontWeight.w600 : FontWeight.w800, fontSize: sub ? 14.5 : 16)),
      subtitle: Text(
        !sub && subCount > 0 ? '$status · $subCount yan dal' : status,
        style: TextStyle(color: has ? cs.onSurfaceVariant : cs.error),
      ),
      trailing: Icon(has ? Icons.edit_rounded : Icons.person_add_alt_1_rounded, color: cs.primary, size: sub ? 20 : 24),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => DepartmentScreen(dep: dep, initialDate: date, parentName: parent?.name)),
      ),
    );
  }
}
