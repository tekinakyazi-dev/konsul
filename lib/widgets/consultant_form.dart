import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repo.dart';
import 'common.dart';

Future<void> showConsultantForm(
  BuildContext context, {
  required String departmentId,
  required DateTime date,
  Consultant? existing,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _ConsultantForm(departmentId: departmentId, date: date, existing: existing),
    ),
  );
}

class _ConsultantForm extends StatefulWidget {
  const _ConsultantForm({required this.departmentId, required this.date, this.existing});
  final String departmentId;
  final DateTime date;
  final Consultant? existing;

  @override
  State<_ConsultantForm> createState() => _ConsultantFormState();
}

class _ConsultantFormState extends State<_ConsultantForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  late final _ext = TextEditingController(text: widget.existing?.extension);
  late final _note = TextEditingController(text: widget.existing?.note);
  late String _title = widget.existing?.title ?? 'Asistan Dr.';
  late String _shift = widget.existing?.shiftType ?? '24 Saat';
  bool _saving = false;
  int _added = 0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          Text(widget.existing == null ? 'Konsültan ekle' : 'Konsültanı düzenle',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          Text('Nöbet türü', style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in shiftTypes)
              ChoiceChip(
                label: ShiftPill(s),
                selected: _shift == s,
                showCheckmark: false,
                onSelected: (_) => setState(() => _shift = s),
              ),
          ]),
          DropdownButtonFormField<String>(
            initialValue: titles.contains(_title) ? _title : titles.first,
            items: titles.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
            onChanged: (v) => setState(() => _title = v!),
            decoration: const InputDecoration(labelText: 'Unvan', prefixIcon: Icon(Icons.school_outlined)),
          ),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Ad Soyad', prefixIcon: Icon(Icons.badge_outlined)),
            textCapitalization: TextCapitalization.words,
            validator: (v) => (v == null || v.trim().length < 3) ? 'Ad soyad girin' : null,
          ),
          Row(spacing: 12, children: [
            Expanded(
              flex: 3,
              child: TextFormField(
                controller: _phone,
                decoration: const InputDecoration(labelText: 'Telefon', prefixIcon: Icon(Icons.phone_outlined)),
                keyboardType: TextInputType.phone,
              ),
            ),
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: _ext,
                decoration: const InputDecoration(labelText: 'Dahili / Bip'),
                keyboardType: TextInputType.number,
              ),
            ),
          ]),
          TextFormField(
            controller: _note,
            decoration: const InputDecoration(
                labelText: 'Not (isteğe bağlı)', hintText: 'Örn. önce servisi arayın', prefixIcon: Icon(Icons.notes)),
            maxLines: 2,
          ),
          if (_added > 0)
            Text('$_added konsültan eklendi. Sıradakini girebilirsiniz.',
                style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700)),
          FilledButton.icon(
            onPressed: _saving ? null : () => _save(),
            icon: const Icon(Icons.check_rounded),
            label: Text(_saving ? 'Kaydediliyor…' : (_added > 0 ? 'Kaydet ve kapat' : 'Kaydet')),
          ),
          if (widget.existing == null)
            OutlinedButton.icon(
              onPressed: _saving ? null : () => _save(another: true),
              icon: const Icon(Icons.playlist_add_rounded),
              label: const Text('Kaydet ve bir tane daha ekle'),
            ),
        ]),
      ),
    );
  }

  Future<void> _save({bool another = false}) async {
    if (!_form.currentState!.validate()) return;
    if (_phone.text.trim().isEmpty && _ext.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Telefon veya dahili hattan en az birini girin.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await Repo.instance.saveConsultant(Consultant(
        id: widget.existing?.id,
        departmentId: widget.departmentId,
        name: _name.text,
        title: _title,
        phone: _phone.text,
        extension: _ext.text,
        shiftDate: widget.existing?.shiftDate ?? widget.date,
        shiftType: _shift,
        note: _note.text,
      ));
      if (!mounted) return;
      if (another) {
        setState(() {
          _saving = false;
          _added++;
          _name.clear();
          _phone.clear();
          _ext.clear();
          _note.clear();
        });
      } else {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(trError(e))));
      }
    }
  }
}
