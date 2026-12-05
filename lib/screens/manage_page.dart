import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/common.dart';
import '../widgets/date_bar.dart';
import 'department_screen.dart';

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
  String _filter = 'missing'; // missing | all | done

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addDepartment(context),
        icon: const Icon(Icons.add_business_rounded),
        label: const Text('Eksik bölüm ekle'),
      ),
      body: DayData(
        date: widget.date,
        builder: (context, deps, byDep) {
          final done = deps.where((d) => (byDep[d.id] ?? []).isNotEmpty).length;
          final ratio = deps.isEmpty ? 0.0 : done / deps.length;
          final list = deps.where((d) {
            final has = (byDep[d.id] ?? []).isNotEmpty;
            if (_filter == 'missing' && has) return false;
            if (_filter == 'done' && !has) return false;
            return _q.isEmpty || norm(d.name).contains(_q);
          }).toList();

          final items = <Widget>[];
          for (final cat in categories) {
            final group = list.where((d) => d.category == cat).toList();
            if (group.isEmpty) continue;
            items.add(SectionLabel('$cat bölümler', color: categoryColor(cs, cat)));
            items.add(Card(
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                for (var i = 0; i < group.length; i++) ...[
                  if (i > 0) const Divider(indent: 64),
                  _DeptTile(dep: group[i], count: (byDep[group[i].id] ?? []).length, date: widget.date),
                ],
              ]),
            ));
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
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: 'missing', label: Text('Eksik (${deps.length - done})')),
                        ButtonSegment(value: 'done', label: Text('Girilen ($done)')),
                        ButtonSegment(value: 'all', label: Text('Tümü (${deps.length})')),
                      ],
                      selected: {_filter},
                      onSelectionChanged: (s) => setState(() => _filter = s.first),
                    ),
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

  Future<void> _addDepartment(BuildContext context) async {
    final ctrl = TextEditingController();
    String cat = 'Dahili';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Eksik bölüm ekle'),
          content: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
            const Text('Listede olmayan bir bölüm varsa ekleyin. Herkesin listesine eklenir.'),
            TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Bölüm adı')),
            DropdownButtonFormField<String>(
              initialValue: cat,
              items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (v) => setS(() => cat = v!),
              decoration: const InputDecoration(labelText: 'Grup'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ekle')),
          ],
        ),
      ),
    );
    if (ok == true && ctrl.text.trim().length > 2) {
      try {
        await Repo.instance.addDepartment(ctrl.text, cat);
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
  const _DeptTile({required this.dep, required this.count, required this.date});
  final Department dep;
  final int count;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final has = count > 0;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: has ? const Color(0xFF16A34A).withValues(alpha: 0.14) : cs.errorContainer.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(has ? Icons.check_rounded : Icons.priority_high_rounded,
            color: has ? const Color(0xFF16A34A) : cs.error, size: 22),
      ),
      title: Text(dep.name, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(has ? '$count konsültan girildi' : 'Henüz girilmedi',
          style: TextStyle(color: has ? cs.onSurfaceVariant : cs.error)),
      trailing: Icon(has ? Icons.edit_rounded : Icons.person_add_alt_1_rounded, color: cs.primary),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => DepartmentScreen(dep: dep, initialDate: date)),
      ),
    );
  }
}
