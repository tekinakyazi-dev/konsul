import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util.dart';

/// Sayfa üstündeki degrade başlık.
class GradientHeader extends StatelessWidget {
  const GradientHeader({super.key, required this.title, this.subtitle, this.trailing, this.children = const []});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final top = MediaQuery.of(context).padding.top;
    return Container(
      decoration: headerDecoration(cs),
      padding: EdgeInsets.fromLTRB(20, top + 18, 20, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, height: 1.1)),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(subtitle!, style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
                    ),
                ]),
              ),
              ?trailing,
            ]),
            ...children,
          ]),
        ),
      ),
    );
  }
}

/// Başlık içindeki beyaz arama kutusu.
class HeaderSearch extends StatelessWidget {
  const HeaderSearch({super.key, required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TextField(
      onChanged: onChanged,
      style: TextStyle(color: cs.onSurface),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded),
        fillColor: cs.surface,
        filled: true,
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
    );
  }
}

/// Bir günün bölümlerini ve konsültanlarını canlı yükler.
class DayData extends StatefulWidget {
  const DayData({super.key, required this.date, required this.builder});
  final DateTime date;
  final Widget Function(BuildContext, List<Department>, Map<String, List<Consultant>>) builder;

  @override
  State<DayData> createState() => _DayDataState();
}

class _DayDataState extends State<DayData> {
  late final Stream<List<Department>> _deps = Repo.instance.departments();
  late Stream<List<Consultant>> _cons = Repo.instance.consultantsForDate(widget.date);

  @override
  void didUpdateWidget(DayData old) {
    super.didUpdateWidget(old);
    if (!sameDay(old.date, widget.date)) _cons = Repo.instance.consultantsForDate(widget.date);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Department>>(
      stream: _deps,
      builder: (context, d) {
        if (d.hasError) return ErrorView(error: d.error!);
        if (!d.hasData) return const Center(child: CircularProgressIndicator());
        return StreamBuilder<List<Consultant>>(
          key: ValueKey(widget.date),
          stream: _cons,
          builder: (context, c) {
            if (c.hasError) return ErrorView(error: c.error!);
            final byDep = <String, List<Consultant>>{};
            for (final x in c.data ?? <Consultant>[]) {
              byDep.putIfAbsent(x.departmentId, () => []).add(x);
            }
            for (final l in byDep.values) {
              l.sort((a, b) => shiftTypes.indexOf(a.shiftType).compareTo(shiftTypes.indexOf(b.shiftType)));
            }
            return widget.builder(context, d.data!, byDep);
          },
        );
      },
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error});
  final Object error;
  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.wifi_off_rounded,
        title: 'Bağlantı sorunu',
        text: trError(error),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.text, this.action});
  final IconData icon;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, spacing: 10, children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: cs.primaryContainer.withValues(alpha: 0.6), shape: BoxShape.circle),
            child: Icon(icon, size: 40, color: cs.primary),
          ),
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          if (text != null) Text(text!, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
          ?action,
        ]),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Row(spacing: 8, children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color ?? Theme.of(context).colorScheme.primary, shape: BoxShape.circle),
          ),
          Text(text,
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]),
      );
}

/// Tek bir konsültan satırı: baş harfler, ad, nöbet türü, telefon ve Ara butonu.
class ConsultantRow extends StatelessWidget {
  const ConsultantRow({super.key, required this.c, this.trailing, this.showMeta = false});
  final Consultant c;
  final Widget? trailing;
  final bool showMeta;

  void _copy(BuildContext context) {
    if (c.phone.isEmpty) return;
    Clipboard.setData(ClipboardData(text: c.phone));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${c.phone} kopyalandı')));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final contact = [
      if (c.phone.isNotEmpty) c.phone,
      if (c.extension.isNotEmpty) 'Dahili ${c.extension}',
    ].join('  ·  ');
    final upd = c.updatedAt == null ? '' : DateFormat('d MMM HH:mm', 'tr_TR').format(c.updatedAt!);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onLongPress: () => _copy(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: cs.primaryContainer,
            child: Text(initials(c.name),
                style: TextStyle(color: cs.onPrimaryContainer, fontWeight: FontWeight.w800)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 3, children: [
              Text('${c.title} ${c.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                ShiftPill(c.shiftType),
                if (contact.isNotEmpty)
                  Text(contact, style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
              ]),
              if (c.note.isNotEmpty)
                Text(c.note, style: TextStyle(color: cs.onSurfaceVariant, fontStyle: FontStyle.italic)),
              if (showMeta && (c.updatedBy.isNotEmpty || upd.isNotEmpty))
                Text('Güncelleyen: ${c.updatedBy.isEmpty ? '-' : c.updatedBy}${upd.isEmpty ? '' : ' · $upd'}',
                    style: TextStyle(fontSize: 12, color: cs.outline)),
            ]),
          ),
          if (trailing != null)
            trailing!
          else if (c.phone.isNotEmpty)
            IconButton.filled(
              tooltip: 'Ara',
              style: IconButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
              icon: const Icon(Icons.call_rounded),
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: c.phone.replaceAll(' ', ''))),
            ),
        ]),
      ),
    );
  }
}

class ShiftPill extends StatelessWidget {
  const ShiftPill(this.shift, {super.key});
  final String shift;
  @override
  Widget build(BuildContext context) {
    final (Color bg, IconData icon) = switch (shift) {
      'Gece' => (const Color(0xFF4F46E5), Icons.nightlight_round),
      'Gündüz' => (const Color(0xFFEA8C00), Icons.wb_sunny_rounded),
      'İcap' => (const Color(0xFF7C3AED), Icons.phone_in_talk_rounded),
      'Mesai Dışı' => (const Color(0xFF0891B2), Icons.schedule_rounded),
      _ => (const Color(0xFF0B6E69), Icons.all_inclusive_rounded),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
        Icon(icon, size: 13, color: bg),
        Text(shift, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: bg)),
      ]),
    );
  }
}
