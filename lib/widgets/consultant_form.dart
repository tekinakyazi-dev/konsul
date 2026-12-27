import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util.dart';
import 'buttons.dart';
import 'common.dart';
import 'motion.dart';

/// Konsültan ekleme / düzenleme tepsisi.
/// [queue] verilirse (eksik bölümler sırayla) kaydettikçe sıradaki bölüme geçer.
Future<void> showConsultantForm(
  BuildContext context, {
  required Department dep,
  required DateTime date,
  Consultant? existing,
  List<Consultant> series = const [],
  List<Department> queue = const [],
}) =>
    showTray(
        context, (_) => _ConsultantForm(dep: dep, date: date, existing: existing, series: series, queue: queue));

class _ConsultantForm extends StatefulWidget {
  const _ConsultantForm(
      {required this.dep, required this.date, required this.existing, required this.series, required this.queue});
  final Department dep;
  final DateTime date;
  final Consultant? existing;

  /// Düzenlenen kayıt sabitse kendisi ve sonraki günleri.
  final List<Consultant> series;
  final List<Department> queue;

  @override
  State<_ConsultantForm> createState() => _ConsultantFormState();
}

enum _Then { close, another, next }

class _ConsultantFormState extends State<_ConsultantForm> with SingleTickerProviderStateMixin, EnterMotion {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  final _nameFocus = FocusNode();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  late final _ext = TextEditingController(text: widget.existing?.extension);
  late final _note = TextEditingController(text: widget.existing?.note);
  late String _title = widget.existing?.title ?? 'Asistan Dr.';
  late String _shift = widget.existing?.shiftType ?? '24 Saat';
  int _at = 0;
  int _added = 0;
  _Then? _running;
  bool _done = false;
  String? _error;
  List<Consultant> _recent = const [];

  // Sabit konsültan: seçilen güne kadar her güne girilir.
  bool _pin = false;
  int? _months = 1; // null: takvimden seçilen gün
  late DateTime _until = _after(1);
  bool _weekends = false;

  /// Düzeltme sonraki günlere de işlensin.
  late bool _wholeSeries = widget.series.length > 1;

  DateTime get _start => widget.existing?.shiftDate ?? widget.date;
  DateTime _after(int months) => DateTime(_start.year, _start.month + months, _start.day - 1);

  bool get _guided => widget.queue.length > 1;
  bool get _hasNext => _at + 1 < widget.queue.length;
  Department get _dep => widget.queue.isEmpty ? widget.dep : widget.queue[_at];

  @override
  void initState() {
    super.initState();
    if (widget.existing == null) _loadRecent();
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _ext, _note]) {
      c.dispose();
    }
    _scroll.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    final id = _dep.id;
    try {
      final l = await Repo.instance.recentConsultants(id);
      if (mounted && id == _dep.id) setState(() => _recent = l.take(8).toList());
    } catch (_) {
      // Öneri gelmezse form yine kullanılır.
    }
  }

  void _fill(Consultant c) {
    HapticFeedback.selectionClick();
    setState(() {
      _name.text = c.name;
      _phone.text = c.phone;
      _ext.text = c.extension;
      _title = c.title;
      _shift = c.shiftType;
      _error = null;
    });
  }

  void _clear() {
    for (final c in [_name, _phone, _ext, _note]) {
      c.clear();
    }
    _error = null;
    _pin = false;
    _done = false;
    _running = null;
  }

  void _next() {
    _form.currentState?.reset(); // alanlar eski değerine döner, ardından temizlenir
    setState(() {
      _at++;
      _added = 0;
      _recent = const [];
      _shift = '24 Saat';
      _clear();
    });
    playEnter(1);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _loadRecent();
  }

  KState _stateOf(_Then t) => _running != t ? KState.idle : (_done ? KState.done : KState.busy);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final day = DateFormat('d MMMM EEEE', 'tr_TR').format(widget.existing?.shiftDate ?? widget.date);

    final fields = Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        Row(spacing: 14, children: [
          LampWindow(lit: _done || _added > 0 || widget.existing != null, width: 40),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
              Text(_dep.name, style: t.titleLarge),
              Text(widget.existing == null ? '$day nöbeti' : 'Kaydı düzenle, $day',
                  style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
            ]),
          ),
          if (_guided)
            Text('${_at + 1} / ${widget.queue.length}',
                style: TextStyle(
                    fontWeight: FontWeight.w700, color: cs.onSurfaceVariant, fontFeatures: phoneFigures)),
        ]),
        if (_added > 0)
          Text('$_added konsültan eklendi, sıradakini girebilirsiniz.',
              style: TextStyle(color: cs.good, fontWeight: FontWeight.w700)),
        if (_recent.isNotEmpty) ...[
          Text('Son nöbetçiler', style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)),
          SizedBox(
            height: 46 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.7),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: _recent.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final c = _recent[i];
                final on = norm(_name.text.trim()) == norm(c.name.trim());
                return Pressable(
                  color: on ? cs.primary : cs.primaryContainer,
                  ink: on ? cs.onPrimary : cs.onPrimaryContainer,
                  radius: BorderRadius.circular(15),
                  pressedRadius: BorderRadius.circular(24),
                  onTap: () => _fill(c),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Center(
                      child: Text(c.name,
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: on ? cs.onPrimary : cs.onPrimaryContainer)),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        ShiftPicker(value: _shift, onChanged: (s) => setState(() => _shift = s)),
        DropdownButtonFormField<String>(
          key: ValueKey('unvan$_title$_at'),
          initialValue: titles.contains(_title) ? _title : titles.first,
          items: titles.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
          onChanged: (v) => setState(() => _title = v!),
          borderRadius: BorderRadius.circular(18),
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          decoration: const InputDecoration(labelText: 'Unvan'),
        ),
        TextFormField(
          controller: _name,
          focusNode: _nameFocus,
          decoration: const InputDecoration(labelText: 'Ad soyad'),
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
          validator: (v) => (v == null || v.trim().length < 3) ? 'Ad soyad yazın' : null,
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
          Expanded(
            flex: 3,
            child: TextFormField(
              controller: _phone,
              decoration: const InputDecoration(labelText: 'Telefon (isteğe bağlı)'),
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
            ),
          ),
          Expanded(
            flex: 2,
            child: TextFormField(
              controller: _ext,
              decoration: const InputDecoration(labelText: 'Dahili / Bip'),
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
            ),
          ),
        ]),
        TextFormField(
          controller: _note,
          decoration: const InputDecoration(labelText: 'Not (isteğe bağlı)', hintText: 'Örn. önce servisi arayın'),
          minLines: 1,
          maxLines: 3,
        ),
        if (widget.series.length > 1)
          SegmentGroup<bool>(
            items: [(true, 'Sonraki ${widget.series.length - 1} günde de'), (false, 'Yalnızca bu gün')],
            value: _wholeSeries,
            onChanged: (v) => setState(() => _wholeSeries = v),
          ),
        _pinPanel(cs),
      ]),
    );

    final busy = _running != null;
    final buttons = <Widget>[
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(_error!, style: TextStyle(color: cs.error, fontWeight: FontWeight.w700)),
        ),
      if (_guided && _hasNext) ...[
        KButton(
          label: _stateOf(_Then.next) == KState.done ? 'Kaydedildi' : 'Kaydet ve sıradaki bölüme geç',
          state: _stateOf(_Then.next),
          onTap: busy ? null : () => _save(_Then.next),
        ),
        const SizedBox(height: 6),
        Row(spacing: 6, children: [
          Expanded(
            flex: 5,
            child: KButton(
                label: 'Kaydet, bir tane daha ekle',
                tone: KTone.tonal,
                height: 50,
                fontSize: 14.5,
                state: _stateOf(_Then.another),
                onTap: busy ? null : () => _save(_Then.another)),
          ),
          Expanded(
            flex: 2,
            child: KButton(
                label: _added > 0 ? 'Geç' : 'Atla',
                tone: KTone.tonal,
                height: 50,
                fontSize: 14.5,
                onTap: busy ? null : _next),
          ),
        ]),
      ] else ...[
        KButton(
          label: _stateOf(_Then.close) == KState.done ? 'Kaydedildi' : 'Kaydet',
          state: _stateOf(_Then.close),
          onTap: busy ? null : () => _save(_Then.close),
        ),
        if (widget.existing == null) ...[
          const SizedBox(height: 6),
          KButton(
            label: 'Kaydet ve bir tane daha ekle',
            tone: KTone.tonal,
            height: 50,
            fontSize: 15,
            state: _stateOf(_Then.another),
            onTap: busy ? null : () => _save(_Then.another),
          ),
        ],
      ],
    ];

    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
          child: entering(fields),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: buttons),
      ),
    ]);
  }

  Widget _pinPanel(ColorScheme cs) {
    final long = DateFormat('d MMMM y', 'tr_TR');
    final n = pinDates(_start, _until, weekends: _weekends).length;
    final has = widget.series.length > 1;
    return Material(
      color: cs.isLight ? const Color(0xFFEAF2F2) : const Color(0xFF17313A),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SwitchListTile(
          value: _pin,
          onChanged: (v) {
            HapticFeedback.selectionClick();
            FocusManager.instance.primaryFocus?.unfocus();
            setState(() => _pin = v);
            if (v) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!_scroll.hasClients) return;
                _scroll.animateTo(_scroll.position.maxScrollExtent,
                    duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
              });
            }
          },
          contentPadding: const EdgeInsets.fromLTRB(16, 2, 10, 2),
          title: Text(has ? 'Süresini uzat' : 'Sabit konsültan'),
          subtitle: Text(has
              ? '${long.format(widget.series.last.shiftDate)} gününe kadar sabit'
              : 'Uzun süre aynı kişiyse her gün yeniden girmeyin'),
        ),
        if (_pin)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
              SegmentGroup<int?>(
                items: const [(1, '1 ay'), (3, '3 ay'), (6, '6 ay'), (null, 'Tarih seç')],
                value: _months,
                onChanged: (m) async {
                  if (m != null) {
                    return setState(() {
                      _months = m;
                      _until = _after(m);
                    });
                  }
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _until,
                    firstDate: DateTime(_start.year, _start.month, _start.day + 1),
                    lastDate: DateTime(_start.year + 1, _start.month, _start.day),
                    helpText: 'Son gün',
                  );
                  if (d != null && mounted) {
                    setState(() {
                      _months = null;
                      _until = d;
                    });
                  }
                },
              ),
              SwitchListTile(
                value: _weekends,
                onChanged: (v) => setState(() => _weekends = v),
                contentPadding: const EdgeInsets.fromLTRB(6, 0, 0, 0),
                dense: true,
                title: const Text('Hafta sonları da'),
              ),
              Text('${long.format(_until)} gününe kadar $n güne girilecek.',
                  style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700)),
            ]),
          ),
      ]),
    );
  }

  Future<void> _save(_Then then) async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _running = then;
      _error = null;
    });
    try {
      final c = Consultant(
        id: widget.existing?.id,
        departmentId: _dep.id,
        name: _name.text,
        title: _title,
        phone: _phone.text,
        extension: _ext.text,
        shiftDate: widget.existing?.shiftDate ?? widget.date,
        shiftType: _shift,
        note: _note.text,
      );
      final repo = Repo.instance;
      if (c.id == null && _pin) {
        final n = await repo.pinConsultant(c, _until, weekends: _weekends);
        if (n == 0) throw const FormatException('Bu kişi seçilen günlere zaten girilmiş.');
      } else {
        if (_wholeSeries) {
          await repo.updateMany([for (final x in widget.series) x.id!], c);
        } else {
          await repo.saveConsultant(c);
        }
        if (_pin) await repo.pinConsultant(c, _until, weekends: _weekends);
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(() {
          _running = null;
          _error = e.message;
        });
      }
      return;
    } catch (e) {
      if (mounted) {
        setState(() {
          _running = null;
          _error = trError(e);
        });
      }
      return;
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() => _done = true);
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    switch (then) {
      case _Then.close:
        Navigator.pop(context);
      case _Then.next:
        _next();
      case _Then.another:
        setState(() {
          _added++;
          _clear();
        });
        _nameFocus.requestFocus();
    }
  }
}

/// Nöbet türü: beş pencere, seçilen yanar.
class ShiftPicker extends StatelessWidget {
  const ShiftPicker({super.key, required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(spacing: 5, children: [
      for (final s in shiftTypes)
        Expanded(
          child: SpringBuilder(
            target: s == value ? 1 : 0,
            spring: Springs.normal,
            builder: (_, t, _) {
              final v = t.clamp(0.0, 1.0);
              final fg = Color.lerp(cs.onSurface, lampInk, v)!;
              final icon = ShiftWindow.iconOf(s);
              return Pressable(
                color: Color.lerp(cs.soft, lamp, v)!,
                ink: fg,
                selected: s == value,
                scale: 0.92,
                radius: BorderRadius.circular(17),
                pressedRadius: BorderRadius.circular(26),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(s);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                  child: Column(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
                    SizedBox(
                      height: 24,
                      child: Center(
                        child: icon != null
                            ? Icon(icon, size: 22, color: fg)
                            : ExcludeSemantics(
                                child: Text('24',
                                    textScaler: TextScaler.noScaling,
                                    style: TextStyle(
                                        fontFamily: wide, fontWeight: FontWeight.w800, fontSize: 17, color: fg)),
                              ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(s, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg)),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
    ]);
  }
}
