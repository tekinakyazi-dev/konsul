import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util.dart';

// ============================================================ Başlık

/// Sayfa üstündeki marka renkli başlık.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.trailing, this.children = const []});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      color: headerColor(Theme.of(context).colorScheme),
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 12, 16, 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 828),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                  Text(title,
                      style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w700, height: 1.2)),
                  if (subtitle != null)
                    Text(subtitle!, style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.88))),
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
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: cs.primary, width: 2)),
      ),
    );
  }
}

// ============================================================ Veri

/// Bir günün bölümlerini ve konsültanlarını canlı yükler.
/// builder'ın son değeri, o günün nöbet listesi geldi mi: gelmeden "girilmedi" denmemeli.
class DayData extends StatefulWidget {
  const DayData({super.key, required this.date, required this.builder, this.loading, this.stale});
  final DateTime date;

  /// Liste güncellenemiyorsa en son doğrulandığı an buraya yazılır (bkz. [StaleBanner]).
  final ValueNotifier<DateTime?>? stale;
  final Widget Function(BuildContext, List<Department>, Map<String, List<Consultant>>, bool loaded) builder;
  final Widget? loading;

  @override
  State<DayData> createState() => _DayDataState();
}

class _DayDataState extends State<DayData> {
  late final Stream<List<Department>> _deps = Repo.instance.departments();
  late Stream<List<Consultant>> _cons = _open();

  Stream<List<Consultant>> _open() {
    final day = widget.date;
    return Repo.instance.consultantsForDate(day, onStale: (at) {
      if (mounted && sameDay(day, widget.date)) widget.stale?.value = at;
    });
  }

  @override
  void didUpdateWidget(DayData old) {
    super.didUpdateWidget(old);
    if (sameDay(old.date, widget.date)) return;
    _cons = _open();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.stale?.value = null;
    });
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
            return widget.builder(context, d.data!, byDep, c.hasData);
          },
        );
      },
    );
  }
}

// ============================================================ Durum ekranları

/// Sunucuya ulaşılamadığında ekranın altında sabit duran uyarı: gösterilen liste eski olabilir.
class StaleBanner extends StatelessWidget {
  const StaleBanner({super.key, required this.stale});
  final ValueNotifier<DateTime?> stale;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<DateTime?>(
      valueListenable: stale,
      builder: (context, at, _) {
        if (at == null) return const SizedBox.shrink();
        final when = DateFormat(sameDay(at, DateTime.now()) ? 'HH:mm' : 'd MMMM HH:mm', 'tr_TR').format(at);
        return Semantics(
          liveRegion: true,
          child: Material(
            color: cs.errorContainer,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(spacing: 12, children: [
                  Icon(Icons.cloud_off_rounded, color: cs.onErrorContainer),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Bağlantı yok, liste eski olabilir',
                            style: TextStyle(color: cs.onErrorContainer, fontWeight: FontWeight.w700)),
                        Text('Son güncelleme: $when. Bağlantı gelince yenilenir.',
                            style: TextStyle(color: cs.onErrorContainer)),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
          ),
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
          Icon(icon, size: 40, color: cs.onSurfaceVariant),
          const SizedBox(height: 4),
          Text(title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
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
      opacity: MediaQuery.of(context).disableAnimations
          ? const AlwaysStoppedAnimation(1)
          : Tween(begin: 0.45, end: 1.0).animate(_c),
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
              bar(double.infinity, 12),
              bar(120, 12),
            ]),
          ),
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 8),
        child: Row(spacing: 8, children: [
          Expanded(
            child: Text(text,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          ?trailing,
        ]),
      );
}

// ============================================================ Kişi

/// Baş harf avatarı (yalnızca profil sayfasında).
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.name, this.size = 46});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
        child: Text(initials(name),
            textScaler: TextScaler.noScaling,
            style: TextStyle(color: brandDeep, fontWeight: FontWeight.w700, fontSize: size * 0.36)),
      );
}

/// Numaralar alt alta hizalansın diye eş genişlikli rakamlar.
const phoneFigures = [FontFeature.tabularFigures()];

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

  Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10)),
          onPressed: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
            Icon(icon, size: 22),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
          ]),
        ),
      );

  return showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${c.title} ${c.name}', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (department != null) Text(department, style: TextStyle(color: cs.onSurfaceVariant)),
          ShiftPill(c.shiftType),
        ]),
        const SizedBox(height: 16),
        if (c.phone.isNotEmpty)
          Text(formatPhone(c.phone),
              style: Theme.of(ctx)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w700, fontFeatures: phoneFigures)),
        if (c.extension.isNotEmpty)
          Text('Dahili / Bip: ${c.extension}',
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontFeatures: phoneFigures)),
        if (c.note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
              Icon(Icons.sticky_note_2_outlined, size: 18, color: cs.onSurfaceVariant),
              Expanded(child: Text(c.note)),
            ]),
          ),
        const SizedBox(height: 16),
        if (c.phone.isNotEmpty) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: callGreen, foregroundColor: Colors.white),
            onPressed: () => launchUrl(Uri(scheme: 'tel', path: _digits(c.phone))),
            icon: const Icon(Icons.call_rounded),
            label: const Text('Ara'),
          ),
          const SizedBox(height: 10),
          Row(spacing: 8, children: [
            action(Icons.sms_outlined, 'SMS', () => launchUrl(Uri(scheme: 'sms', path: _digits(c.phone)))),
            if (wa != null)
              action(Icons.chat_outlined, 'WhatsApp',
                  () => launchUrl(Uri.parse('https://wa.me/$wa'), mode: LaunchMode.externalApplication)),
            action(Icons.copy_rounded, 'Kopyala', () {
              Clipboard.setData(ClipboardData(text: c.phone));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${c.phone} kopyalandı')));
            }),
          ]),
        ],
        if (c.updatedBy.isNotEmpty || upd.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('Güncelleyen: ${c.updatedBy.isEmpty ? '-' : c.updatedBy}${upd.isEmpty ? '' : ' · $upd'}',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ),
      ]),
    ),
  );
}

/// Tek bir konsültan satırı: ad, nöbet türü, numara ve Ara düğmesi. Dokununca iletişim menüsü açılır.
class ConsultantRow extends StatelessWidget {
  const ConsultantRow({super.key, required this.c, this.trailing, this.showMeta = false, this.department});
  final Consultant c;
  final Widget? trailing;
  final bool showMeta;
  final String? department;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final upd = c.updatedAt == null ? '' : DateFormat('d MMM HH:mm', 'tr_TR').format(c.updatedAt!);
    final number = TextStyle(
        fontSize: 15, color: cs.onSurface, fontWeight: FontWeight.w600, fontFeatures: phoneFigures);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => showContactSheet(context, c, department: department),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(spacing: 12, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: '${c.title} ', style: TextStyle(color: cs.onSurfaceVariant)),
                  TextSpan(text: c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
                style: const TextStyle(fontSize: 16),
              ),
              Wrap(spacing: 12, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (c.phone.isNotEmpty) Text(formatPhone(c.phone), style: number),
                if (c.extension.isNotEmpty) Text('Dahili ${c.extension}', style: number),
                ShiftPill(c.shiftType),
              ]),
              if (c.note.isNotEmpty) Text(c.note, style: TextStyle(color: cs.onSurfaceVariant)),
              if (showMeta && (c.updatedBy.isNotEmpty || upd.isNotEmpty))
                Text('Güncelleyen: ${c.updatedBy.isEmpty ? '-' : c.updatedBy}${upd.isEmpty ? '' : ' · $upd'}',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ]),
          ),
          if (trailing != null)
            trailing!
          else if (c.phone.isNotEmpty)
            IconButton.filled(
              tooltip: '${c.name} ara',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              style: IconButton.styleFrom(backgroundColor: callGreen, foregroundColor: Colors.white),
              icon: const Icon(Icons.call_rounded),
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: _digits(c.phone))),
            ),
        ]),
      ),
    );
  }
}

/// Nöbet türü. "24 Saat" olağan durum olduğu için sessiz; saatle sınırlı türler koyu yazılır.
class ShiftPill extends StatelessWidget {
  const ShiftPill(this.shift, {super.key});
  final String shift;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final icon = switch (shift) {
      'Gece' => Icons.nightlight_round,
      'Gündüz' => Icons.wb_sunny_rounded,
      'İcap' => Icons.phone_in_talk_rounded,
      'Mesai Dışı' => Icons.schedule_rounded,
      _ => null,
    };
    final fg = icon == null ? cs.onSurfaceVariant : cs.onSurface;
    return Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
      if (icon != null) Icon(icon, size: 15, color: fg),
      Text(shift, style: TextStyle(fontSize: 14, fontWeight: icon == null ? FontWeight.w500 : FontWeight.w700, color: fg)),
    ]);
  }
}
