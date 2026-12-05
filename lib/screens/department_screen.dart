import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../widgets/consultant_form.dart';
import '../widgets/date_bar.dart';

class DepartmentScreen extends StatefulWidget {
  const DepartmentScreen({super.key, required this.dep, required this.initialDate});
  final Department dep;
  final DateTime initialDate;

  @override
  State<DepartmentScreen> createState() => _DepartmentScreenState();
}

class _DepartmentScreenState extends State<DepartmentScreen> {
  late DateTime _date = widget.initialDate;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.dep.name),
        actions: [
          IconButton(
            tooltip: 'Dünkü listeyi bu güne kopyala',
            icon: const Icon(Icons.copy_all_outlined),
            onPressed: _copyPrev,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showConsultantForm(context, departmentId: widget.dep.id, date: _date),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Konsültan ekle'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(children: [
            DateBar(date: _date, onChanged: (d) => setState(() => _date = d)),
            Expanded(
              child: StreamBuilder<List<Consultant>>(
                key: ValueKey(_date),
                stream: Repo.instance.consultantsForDate(_date),
                builder: (context, snap) {
                  if (snap.hasError) return Center(child: Text('Hata: ${snap.error}'));
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  final list = snap.data!.where((c) => c.departmentId == widget.dep.id).toList()
                    ..sort((a, b) => shiftTypes.indexOf(a.shiftType).compareTo(shiftTypes.indexOf(b.shiftType)));
                  if (list.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          'Bu gün için konsültan girilmemiş.\nBiliyorsanız “Konsültan ekle” ile ekleyin — herkes anında görür.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.only(bottom: 96, top: 4),
                    children: list.map((c) => _ConsultantCard(c: c)).toList(),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _copyPrev() async {
    final n = await Repo.instance.copyFromPreviousDay(widget.dep.id, _date, await Repo.instance.myName());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(n == 0 ? 'Önceki günde kayıt yok.' : '$n kayıt kopyalandı.'),
    ));
  }
}

class _ConsultantCard extends StatelessWidget {
  const _ConsultantCard({required this.c});
  final Consultant c;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final upd = c.updatedAt == null ? '' : DateFormat('d MMM HH:mm', 'tr_TR').format(c.updatedAt!);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('${c.title} ${c.name}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            Chip(label: Text(c.shiftType), visualDensity: VisualDensity.compact),
          ]),
          if (c.phone.isNotEmpty || c.extension.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                [if (c.phone.isNotEmpty) c.phone, if (c.extension.isNotEmpty) 'Dahili: ${c.extension}'].join('   •   '),
                style: const TextStyle(fontSize: 16),
              ),
            ),
          if (c.note.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(c.note)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: Text(
                'Güncelleyen: ${c.updatedBy.isEmpty ? 'anonim' : c.updatedBy}${upd.isEmpty ? '' : ' • $upd'}',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ),
            if (c.phone.isNotEmpty) ...[
              IconButton(
                tooltip: 'Kopyala',
                icon: const Icon(Icons.copy, size: 20),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: c.phone));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Numara kopyalandı')));
                },
              ),
              IconButton.filled(
                tooltip: 'Ara',
                icon: const Icon(Icons.call),
                onPressed: () => launchUrl(Uri(scheme: 'tel', path: c.phone.replaceAll(' ', ''))),
              ),
            ],
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'edit') {
                  showConsultantForm(context, departmentId: c.departmentId, date: c.shiftDate, existing: c);
                } else if (v == 'del') {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Silinsin mi?'),
                      content: Text('${c.name} bu nöbet listesinden kaldırılacak.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
                        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
                      ],
                    ),
                  );
                  if (ok == true) await Repo.instance.deleteConsultant(c.id!);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                PopupMenuItem(value: 'del', child: Text('Sil')),
              ],
            ),
          ]),
        ]),
      ),
    );
  }
}
