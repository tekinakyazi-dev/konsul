import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util.dart';

// ============================================================ Başlık

/// Sayfa üstündeki degrade başlık; arkada yumuşak ışık halkaları ve silik bir artı işareti.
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
    final t = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: Container(
        decoration: headerDecoration(cs),
        child: Stack(children: [
          const Positioned.fill(child: CustomPaint(painter: _HeaderDecor())),
          Padding(
            padding: EdgeInsets.fromLTRB(20, top + 20, 20, 22),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title,
                            style: t.headlineSmall?.copyWith(
                                color: Colors.white, fontWeight: FontWeight.w800, height: 1.1, letterSpacing: -0.4)),
                        if (subtitle != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(subtitle!,
                                style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.82))),
                          ),
                      ]),
                    ),
                    ?trailing,
                  ]),
                  ...children,
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _HeaderDecor extends CustomPainter {
  const _HeaderDecor();
  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..shader = RadialGradient(colors: [brandMint.withValues(alpha: 0.28), brandMint.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: Offset(size.width * 0.92, 10), radius: size.width * 0.55));
    canvas.drawCircle(Offset(size.width * 0.92, 10), size.width * 0.55, glow);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.08);
    canvas.drawCircle(Offset(size.width * 0.05, size.height * 1.05), size.height * 0.55, ring);
    canvas.drawCircle(Offset(size.width * 0.05, size.height * 1.05), size.height * 0.8, ring);
    // silik tıbbi artı
    final plus = Paint()..color = Colors.white.withValues(alpha: 0.06);
    final c = Offset(size.width - 40, size.height - 34);
    const w = 18.0, l = 46.0;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: w, height: l * 2), const Radius.circular(6)), plus);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: l * 2, height: w), const Radius.circular(6)), plus);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Başlık içindeki cam görünümlü küçük istatistik etiketi.
class HeaderStat extends StatelessWidget {
  const HeaderStat({super.key, required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
          Icon(icon, size: 16, color: brandMint),
          Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
        ]),
      );
}

/// Başlık içindeki arama kutusu.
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
        fillColor: cs.surfaceContainerLowest,
        filled: true,
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: brandMint, width: 2)),
      ),
    );
  }
}

// ============================================================ Veri

/// Bir günün bölümlerini ve konsültanlarını canlı yükler.
class DayData extends StatefulWidget {
  const DayData({super.key, required this.date, required this.builder, this.loading});
  final DateTime date;
  final Widget Function(BuildContext, List<Department>, Map<String, List<Consultant>>) builder;
  final Widget? loading;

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
        if (!d.hasData) return widget.loading ?? const SkeletonList();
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

// ============================================================ Durum ekranları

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
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [cs.primaryContainer, cs.primaryContainer.withValues(alpha: 0.35)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Icon(icon, size: 40, color: cs.primary),
          ),
          const SizedBox(height: 4),
          Text(title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          if (text != null) Text(text!, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
          ?action,
        ]),
      ),
    );
  }
}

/// Yüklenirken nabız gibi atan gri kart iskeletleri.
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key, this.count = 4, this.top = 0});
  final int count;
  final double top;
  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
        );
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(16, widget.top + 16, 16, 16),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: widget.count,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, _) => Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
              bar(160, 16),
              Row(spacing: 12, children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: cs.surfaceContainerHighest, shape: BoxShape.circle),
                ),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
                    bar(double.infinity, 12),
                    bar(120, 10),
                  ]),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Listede kartların sırayla, hafifçe yukarı kayarak belirmesi.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + math.min(index, 8) * 55),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 18), child: c),
      ),
      child: child,
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.color, this.trailing});
  final String text;
  final Color? color;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Row(spacing: 8, children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color ?? Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Expanded(
            child: Text(text,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface)),
          ),
          ?trailing,
        ]),
      );
}

// ============================================================ Kişi

/// İsimden renk alan, degrade baş harf avatarı.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.name, this.size = 46});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = personColor(name);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(c, Colors.white, 0.18)!, Color.lerp(c, Colors.black, 0.12)!],
        ),
      ),
      child: Text(initials(name),
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.36)),
    );
  }
}

String _digits(String p) => p.replaceAll(RegExp(r'\D'), '');

/// Türkiye cep numarasını WhatsApp biçimine çevirir (05xx… → 905xx…).
String? _waNumber(String p) {
  var d = _digits(p);
  if (d.startsWith('0')) d = '9$d';
  if (d.length == 10 && d.startsWith('5')) d = '90$d';
  return d.length >= 11 ? d : null;
}

/// Kişiye dokununca açılan iletişim menüsü: Ara, SMS, WhatsApp, kopyala.
Future<void> showContactSheet(BuildContext context, Consultant c, {String? department}) {
  final cs = Theme.of(context).colorScheme;
  final upd = c.updatedAt == null ? '' : DateFormat('d MMM HH:mm', 'tr_TR').format(c.updatedAt!);
  final wa = c.phone.isEmpty ? null : _waNumber(c.phone);

  Widget action(IconData icon, String label, Color color, VoidCallback onTap) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(spacing: 8, children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
                child: Icon(icon, color: Colors.white),
              ),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );

  return showModalBottomSheet(
    context: context,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(spacing: 14, children: [
          PersonAvatar(name: c.name, size: 60),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
              Text('${c.title} ${c.name}',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              if (department != null) Text(department, style: TextStyle(color: cs.onSurfaceVariant)),
              ShiftPill(c.shiftType),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        if (c.phone.isNotEmpty || c.extension.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
              if (c.phone.isNotEmpty)
                Text(c.phone, style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              if (c.extension.isNotEmpty)
                Text('Dahili / Bip: ${c.extension}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
            ]),
          ),
        if (c.note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
              Icon(Icons.sticky_note_2_outlined, size: 18, color: cs.onSurfaceVariant),
              Expanded(child: Text(c.note)),
            ]),
          ),
        const SizedBox(height: 16),
        if (c.phone.isNotEmpty)
          Row(children: [
            action(Icons.call_rounded, 'Ara', callGreen,
                () => launchUrl(Uri(scheme: 'tel', path: _digits(c.phone)))),
            action(Icons.sms_rounded, 'SMS', const Color(0xFF3B82F6),
                () => launchUrl(Uri(scheme: 'sms', path: _digits(c.phone)))),
            if (wa != null)
              action(Icons.chat_rounded, 'WhatsApp', const Color(0xFF25D366),
                  () => launchUrl(Uri.parse('https://wa.me/$wa'), mode: LaunchMode.externalApplication)),
            action(Icons.copy_rounded, 'Kopyala', const Color(0xFF64748B), () {
              Clipboard.setData(ClipboardData(text: c.phone));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${c.phone} kopyalandı')));
            }),
          ]),
        if (c.updatedBy.isNotEmpty || upd.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('Güncelleyen: ${c.updatedBy.isEmpty ? '-' : c.updatedBy}${upd.isEmpty ? '' : ' · $upd'}',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: cs.outline)),
          ),
      ]),
    ),
  );
}

/// Tek bir konsültan satırı: avatar, ad, nöbet türü, telefon ve Ara butonu. Dokununca iletişim menüsü açılır.
class ConsultantRow extends StatelessWidget {
  const ConsultantRow({super.key, required this.c, this.trailing, this.showMeta = false, this.department});
  final Consultant c;
  final Widget? trailing;
  final bool showMeta;
  final String? department;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final contact = [
      if (c.phone.isNotEmpty) c.phone,
      if (c.extension.isNotEmpty) 'Dahili ${c.extension}',
    ].join('  ·  ');
    final upd = c.updatedAt == null ? '' : DateFormat('d MMM HH:mm', 'tr_TR').format(c.updatedAt!);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => showContactSheet(context, c, department: department),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, spacing: 12, children: [
          PersonAvatar(name: c.name),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: '${c.title} ', style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                  TextSpan(text: c.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                ]),
                style: const TextStyle(fontSize: 15.5),
              ),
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
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: callGreen.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4))],
              ),
              child: IconButton.filled(
                tooltip: 'Ara',
                style: IconButton.styleFrom(backgroundColor: callGreen, foregroundColor: Colors.white),
                icon: const Icon(Icons.call_rounded),
                onPressed: () => launchUrl(Uri(scheme: 'tel', path: _digits(c.phone))),
              ),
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (Color bg, IconData icon) = switch (shift) {
      'Gece' => (const Color(0xFF6366F1), Icons.nightlight_round),
      'Gündüz' => (const Color(0xFFE08A00), Icons.wb_sunny_rounded),
      'İcap' => (const Color(0xFF9333EA), Icons.phone_in_talk_rounded),
      'Mesai Dışı' => (const Color(0xFF0891B2), Icons.schedule_rounded),
      _ => (const Color(0xFF0D9488), Icons.all_inclusive_rounded),
    };
    final fg = dark ? Color.lerp(bg, Colors.white, 0.35)! : bg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg.withValues(alpha: dark ? 0.22 : 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
        Icon(icon, size: 13, color: fg),
        Text(shift, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
      ]),
    );
  }
}
