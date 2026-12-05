import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../widgets/date_bar.dart';
import 'department_screen.dart';

DateTime currentShiftDate() {
  final now = DateTime.now();
  final d = DateTime(now.year, now.month, now.day);
  return now.hour < AppConfig.shiftChangeHour ? d.subtract(const Duration(days: 1)) : d;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  DateTime _date = currentShiftDate();
  String _query = '';
  bool _onlyMissing = false;

  String _norm(String s) => s
      .toLowerCase()
      .replaceAll('ı', 'i')
      .replaceAll('İ', 'i')
      .replaceAll('ş', 's')
      .replaceAll('ğ', 'g')
      .replaceAll('ü', 'u')
      .replaceAll('ö', 'o')
      .replaceAll('ç', 'c');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text(AppConfig.appName, style: TextStyle(fontWeight: FontWeight.w800)),
          Text(AppConfig.slogan, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        ]),
        actions: [
          IconButton(
            tooltip: 'Adımı ayarla',
            icon: const Icon(Icons.badge_outlined),
            onPressed: () => _askName(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addDepartment(context),
        icon: const Icon(Icons.add_business_outlined),
        label: const Text('Bölüm ekle'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900), // web'de okunaklı genişlik
          child: Column(children: [
            DateBar(date: _date, onChanged: (d) => setState(() => _date = d)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Bölüm veya hekim ara…',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _query = _norm(v)),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: FilterChip(
                  label: const Text('Sadece girilmemiş bölümler'),
                  selected: _onlyMissing,
                  onSelected: (v) => setState(() => _onlyMissing = v),
                ),
              ),
            ),
            Expanded(
              child: StreamBuilder<List<Department>>(
                stream: Repo.instance.departments(),
                builder: (context, depSnap) {
                  if (depSnap.hasError) return _error(depSnap.error);
                  if (!depSnap.hasData) return const Center(child: CircularProgressIndicator());
                  return StreamBuilder<List<Consultant>>(
                    key: ValueKey(_date),
                    stream: Repo.instance.consultantsForDate(_date),
                    builder: (context, conSnap) {
                      final cons = conSnap.data ?? [];
                      final byDep = <String, List<Consultant>>{};
                      for (final c in cons) {
                        byDep.putIfAbsent(c.departmentId, () => []).add(c);
                      }
                      final deps = depSnap.data!.where((d) {
                        final list = byDep[d.id] ?? [];
                        if (_onlyMissing && list.isNotEmpty) return false;
                        if (_query.isEmpty) return true;
                        return _norm(d.name).contains(_query) ||
                            list.any((c) => _norm(c.name).contains(_query));
                      }).toList();

                      final filled = depSnap.data!.where((d) => (byDep[d.id] ?? []).isNotEmpty).length;
                      return Column(children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
                          child: LinearProgressIndicator(
                            value: depSnap.data!.isEmpty ? 0 : filled / depSnap.data!.length,
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        Text('$filled / ${depSnap.data!.length} bölüm girildi',
                            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                        Expanded(child: _list(context, deps, byDep)),
                      ]);
                    },
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _list(BuildContext context, List<Department> deps, Map<String, List<Consultant>> byDep) {
    final items = <Widget>[];
    for (final cat in [...categories, 'Diğer']) {
      final group = deps.where((d) => (categories.contains(d.category) ? d.category : 'Diğer') == cat).toList();
      if (group.isEmpty) continue;
      items.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text('${cat == 'Destek' ? 'Destek / Laboratuvar' : cat} Bölümler',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      ));
      for (final d in group) {
        items.add(_DepartmentTile(dep: d, consultants: byDep[d.id] ?? [], date: _date));
      }
    }
    if (items.isEmpty) return const Center(child: Text('Sonuç yok'));
    return ListView(padding: const EdgeInsets.only(bottom: 96), children: items);
  }

  Widget _error(Object? e) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Bağlantı hatası. İnterneti kontrol edin.\n\n$e', textAlign: TextAlign.center),
        ),
      );

  Future<void> _askName(BuildContext context) async {
    final ctrl = TextEditingController(text: await Repo.instance.myName());
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Adınız'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'Örn. Dr. Ayşe K. (Acil)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Kaydet')),
        ],
      ),
    );
    if (ok == true) await Repo.instance.setMyName(ctrl.text);
  }

  Future<void> _addDepartment(BuildContext context) async {
    final ctrl = TextEditingController();
    String cat = 'Dahili';
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setS) => AlertDialog(
          title: const Text('Eksik bölüm ekle'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Bölüm adı')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: cat,
              items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (v) => setS(() => cat = v!),
              decoration: const InputDecoration(labelText: 'Grup'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Ekle')),
          ],
        ),
      ),
    );
    if (ok == true && ctrl.text.trim().length > 2) {
      try {
        await Repo.instance.addDepartment(ctrl.text, cat);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Bu bölüm zaten var olabilir.')));
        }
      }
    }
  }
}

class _DepartmentTile extends StatelessWidget {
  const _DepartmentTile({required this.dep, required this.consultants, required this.date});
  final Department dep;
  final List<Consultant> consultants;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final empty = consultants.isEmpty;
    final last = consultants
        .map((c) => c.updatedAt)
        .whereType<DateTime>()
        .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: empty ? cs.errorContainer : cs.primaryContainer,
          child: Icon(empty ? Icons.priority_high : Icons.medical_services_outlined,
              color: empty ? cs.onErrorContainer : cs.onPrimaryContainer),
        ),
        title: Text(dep.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          empty
              ? 'Henüz girilmedi — eklemek için dokun'
              : '${consultants.map((c) => c.name).join(', ')}'
                  '${last != null ? '  •  ${DateFormat('HH:mm', 'tr_TR').format(last)}' : ''}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: empty ? cs.error : null),
        ),
        trailing: empty ? null : Chip(label: Text('${consultants.length}')),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => DepartmentScreen(dep: dep, initialDate: date)),
        ),
      ),
    );
  }
}
