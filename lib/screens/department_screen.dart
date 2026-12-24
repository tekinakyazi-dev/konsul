import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../util.dart';
import '../widgets/common.dart';
import '../widgets/consultant_form.dart';
import '../widgets/date_bar.dart';

/// Bir bölümün nöbetçilerini ekleme / düzenleme / silme ekranı.
class DepartmentScreen extends StatefulWidget {
  const DepartmentScreen({super.key, required this.dep, required this.initialDate, this.parentName});
  final Department dep;
  final DateTime initialDate;
  final String? parentName;

  @override
  State<DepartmentScreen> createState() => _DepartmentScreenState();
}

class _DepartmentScreenState extends State<DepartmentScreen> {
  late DateTime _date = widget.initialDate;
  final _stale = ValueNotifier<DateTime?>(null);
  late Stream<List<Consultant>> _stream = _open(_date);

  Stream<List<Consultant>> _open(DateTime day) => Repo.instance.consultantsForDate(day, onStale: (at) {
        if (mounted && sameDay(day, _date)) _stale.value = at;
      });

  @override
  void dispose() {
    _stale.dispose();
    super.dispose();
  }

  void _setDate(DateTime d) => setState(() {
        _date = d;
        _stale.value = null;
        _stream = _open(d);
      });

  void _add() => showConsultantForm(context, departmentId: widget.dep.id, date: _date);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.dep.name),
          Text(widget.parentName != null ? '${widget.parentName} yan dalı' : '${widget.dep.category} · konsültan girişi',
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, fontWeight: FontWeight.w500)),
        ]),
      ),
      bottomNavigationBar: StaleBanner(stale: _stale),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Konsültan ekle'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: DateBar(date: _date, onChanged: _setDate),
            ),
            Expanded(
              child: StreamBuilder<List<Consultant>>(
                key: ValueKey(_date),
                stream: _stream,
                builder: (context, snap) {
                  if (snap.hasError) return ErrorView(error: snap.error!);
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  final list = snap.data!.where((c) => c.departmentId == widget.dep.id).toList()
                    ..sort((a, b) => shiftTypes.indexOf(a.shiftType).compareTo(shiftTypes.indexOf(b.shiftType)));
                  if (list.isEmpty) {
                    return EmptyState(
                      icon: Icons.person_search_rounded,
                      title: 'Bu gün için konsültan girilmemiş',
                      text: 'Nöbetçiyi biliyorsanız ekleyin; herkesin ekranına anında düşer.',
                      action: Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                        FilledButton.icon(
                          onPressed: _add,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Konsültan ekle'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _copyPrev,
                          icon: const Icon(Icons.copy_all_rounded),
                          label: const Text('Dünküyle aynı'),
                        ),
                      ]),
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                          child: Column(children: [
                            for (var i = 0; i < list.length; i++) ...[
                              if (i > 0) const Divider(),
                              ConsultantRow(
                                c: list[i],
                                showMeta: true,
                                trailing: _menu(context, list[i]),
                              ),
                            ],
                          ]),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _add,
                        icon: const Icon(Icons.person_add_alt_1_rounded),
                        label: Text('Bir konsültan daha ekle (şu an ${list.length})'),
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _copyPrev,
                          icon: const Icon(Icons.copy_all_rounded),
                          label: const Text('Dünkü listeyi de ekle'),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _menu(BuildContext context, Consultant c) => PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert_rounded),
        onSelected: (v) async {
          if (v == 'edit') {
            showConsultantForm(context, departmentId: c.departmentId, date: c.shiftDate, existing: c);
          } else if (v == 'del') {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                icon: const Icon(Icons.delete_outline_rounded),
                title: const Text('Silinsin mi?'),
                content: Text('${c.title} ${c.name} bu nöbet listesinden kaldırılacak.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Sil'),
                  ),
                ],
              ),
            );
            if (ok == true) {
              try {
                await Repo.instance.deleteConsultant(c.id!);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(trError(e))));
                }
              }
            }
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_rounded), title: Text('Düzenle'))),
          PopupMenuItem(
              value: 'del', child: ListTile(leading: Icon(Icons.delete_outline_rounded), title: Text('Sil'))),
        ],
      );

  Future<void> _copyPrev() async {
    try {
      final n = await Repo.instance.copyFromPreviousDay(widget.dep.id, _date);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(n == 0 ? 'Önceki gün için bu bölümde kayıt yok.' : '$n kayıt dünkü listeden eklendi.'),
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(trError(e))));
    }
  }
}
