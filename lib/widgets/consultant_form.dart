import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repo.dart';

Future<void> showConsultantForm(
  BuildContext context, {
  required String departmentId,
  required DateTime date,
  Consultant? existing,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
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
  final _by = TextEditingController();
  late String _title = widget.existing?.title ?? 'Asistan Dr.';
  late String _shift = widget.existing?.shiftType ?? '24 Saat';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    Repo.instance.myName().then((v) => _by.text = v);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.existing == null ? 'Konsültan ekle' : 'Konsültanı düzenle',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<String>(
                initialValue: _title,
                items: titles.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                onChanged: (v) => setState(() => _title = v!),
                decoration: const InputDecoration(labelText: 'Unvan'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<String>(
                initialValue: _shift,
                items: shiftTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                onChanged: (v) => setState(() => _shift = v!),
                decoration: const InputDecoration(labelText: 'Nöbet'),
              ),
            ),
          ]),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Ad Soyad *'),
            textCapitalization: TextCapitalization.words,
            validator: (v) => (v == null || v.trim().length < 3) ? 'Ad soyad girin' : null,
          ),
          TextFormField(
            controller: _phone,
            decoration: const InputDecoration(labelText: 'Telefon', hintText: '05xx xxx xx xx'),
            keyboardType: TextInputType.phone,
          ),
          TextFormField(
            controller: _ext,
            decoration: const InputDecoration(labelText: 'Dahili hat / Bip'),
            keyboardType: TextInputType.number,
          ),
          TextFormField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'Not', hintText: 'Örn. önce servisi arayın'),
            maxLines: 2,
          ),
          TextFormField(
            controller: _by,
            decoration: const InputDecoration(labelText: 'Ekleyen (sizin adınız)'),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_saving ? 'Kaydediliyor…' : 'Kaydet'),
          ),
        ]),
      ),
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_phone.text.trim().isEmpty && _ext.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Telefon veya dahili hattan en az birini girin.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await Repo.instance.setMyName(_by.text);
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
        updatedBy: _by.text,
      ));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kaydedilemedi: $e')));
      }
    }
  }
}
