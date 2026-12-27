import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/favorites.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util.dart';
import 'buttons.dart';
import 'motion.dart';
import 'scene.dart';

// ============================================================ Başlık içerikleri

/// Gökyüzündeki başlık: büyük yazı, altında açıklama, sağda gün değiştirme.
class DayHead extends StatelessWidget {
  const DayHead({super.key, required this.title, required this.subtitle, required this.date, required this.onDate});
  final Widget title;
  final String subtitle;
  final DateTime date;
  final ValueChanged<DateTime> onDate;

  @override
  Widget build(BuildContext context) {
    final today = currentShiftDate();
    final glass = Colors.white.withValues(alpha: 0.2);
    void go(int days) {
      HapticFeedback.selectionClick();
      onDate(DateTime(date.year, date.month, date.day + days));
    }

    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 0, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
            Expanded(
              child: Semantics(
                button: true,
                hint: 'Takvimden gün seç',
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2024),
                      lastDate: today.add(const Duration(days: 365)),
                    );
                    if (d != null) onDate(d);
                  },
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                    HeadTitle(child: title),
                    HeadNote(subtitle),
                  ]),
                ),
              ),
            ),
            IconTile(
                icon: Icons.chevron_left_rounded, label: 'Önceki gün', color: glass, ink: Colors.white, onTap: () => go(-1)),
            IconTile(
                icon: Icons.chevron_right_rounded, label: 'Sonraki gün', color: glass, ink: Colors.white, onTap: () => go(1)),
          ]),
          if (!sameDay(date, today))
            Pressable(
              color: lamp,
              ink: lampInk,
              radius: BorderRadius.circular(14),
              pressedRadius: BorderRadius.circular(20),
              onTap: () {
                HapticFeedback.selectionClick();
                onDate(today);
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Text('Bugüne dön', style: TextStyle(color: lampInk, fontWeight: FontWeight.w700, height: 1.2)),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Başlık yazısı: sığmazsa küçülür, asla kesilmez.
class HeadTitle extends StatelessWidget {
  const HeadTitle({super.key, required this.child, this.size = 25});
  final Widget child;
  final double size;
  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: DefaultTextStyle(
          style: TextStyle(
              fontFamily: wide,
              fontSize: size,
              fontWeight: FontWeight.w700,
              height: 1.2,
              letterSpacing: -0.3,
              color: Colors.white),
          child: child,
        ),
      );
}

class HeadNote extends StatelessWidget {
  const HeadNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(color: Colors.white, fontSize: 14.5, height: 1.35, fontWeight: FontWeight.w600));
}

/// Değişince yuvarlanarak sayan sayı.
class CountText extends StatelessWidget {
  const CountText(this.value, {super.key, this.format, this.style});
  final int value;
  final String Function(int)? format;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: value.toDouble()),
        duration: calmMotion ? Duration.zero : const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => Text(format == null ? '${v.round()}' : format!(v.round()), style: style),
      );
}

/// Yer çizgisindeki arama kutusu.
class SearchField extends StatefulWidget {
  const SearchField({super.key, required this.hint, required this.onChanged, this.onFocus});
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback? onFocus;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final shape = BorderRadius.circular(18);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.6,
      child: TextField(
        controller: _text,
        onTap: widget.onFocus,
        onChanged: (v) {
          setState(() {});
          widget.onChanged(v);
        },
        textInputAction: TextInputAction.search,
        style: TextStyle(color: cs.onSurface, fontSize: 16, fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w500),
          prefixIcon: Icon(Icons.search_rounded, color: cs.onSurfaceVariant),
          suffixIcon: _text.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Aramayı temizle',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () {
                    _text.clear();
                    setState(() {});
                    widget.onChanged('');
                    FocusScope.of(context).unfocus();
                  },
                ),
          fillColor: cs.isLight ? Colors.white : const Color(0xFF17313A),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(borderRadius: shape, borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: shape, borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(borderRadius: shape, borderSide: const BorderSide(color: lamp, width: 2.5)),
        ),
      ),
    );
  }
}

// ============================================================ Veri

/// Bir günün bölümlerini ve konsültanlarını canlı yükler; sahnedeki pencereleri de yakar.
/// builder'ın son değeri, o günün nöbet listesi geldi mi: gelmeden "girilmedi" denmemeli.
class DayData extends StatefulWidget {
  const DayData({super.key, required this.date, required this.builder, this.stale});
  final DateTime date;

  /// Liste güncellenemiyorsa en son doğrulandığı an buraya yazılır (bkz. [StaleBanner]).
  final ValueNotifier<DateTime?>? stale;
  final Widget Function(BuildContext, List<Department>, Map<String, List<Consultant>>, bool loaded) builder;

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
      builder: (context, d) => StreamBuilder<List<Consultant>>(
        key: ValueKey(widget.date),
        stream: _cons,
        builder: (context, c) {
          final deps = d.data ?? const <Department>[];
          final byDep = <String, List<Consultant>>{};
          for (final x in c.data ?? const <Consultant>[]) {
            byDep.putIfAbsent(x.departmentId, () => []).add(x);
          }
          for (final l in byDep.values) {
            l.sort((a, b) => shiftTypes.indexOf(a.shiftType).compareTo(shiftTypes.indexOf(b.shiftType)));
          }
          final loaded = d.hasData && c.hasData;
          // Form ya da bölüm sayfası üstteyken bekler; dönünce pencere göz önünde yanar.
          if (loaded && TabVisible.of(context) && (ModalRoute.isCurrentOf(context) ?? true)) {
            final lit = {...byDep.keys};
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) SceneScope.of(this.context).lights.show(deps, lit);
            });
          }
          final error = d.error ?? c.error;
          return DayError(
            error: loaded ? null : error,
            child: Builder(builder: (context) => widget.builder(context, deps, byDep, loaded)),
          );
        },
      ),
    );
  }
}

/// Hiç veri gelmediyse sebebini sayfaya taşır; başlık ve menü yerinde kalır.
class DayError extends InheritedWidget {
  const DayError({super.key, required this.error, required super.child});
  final Object? error;
  static Object? of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<DayError>()?.error;
  @override
  bool updateShouldNotify(DayError old) => old.error != error;
}

// ============================================================ Durum ekranları

/// Sunucuya ulaşılamadığında menünün üstünde sabit duran uyarı: gösterilen liste eski olabilir.
class StaleBanner extends StatelessWidget {
  const StaleBanner({super.key, required this.stale, this.safeBottom = false});
  final ValueNotifier<DateTime?> stale;
  final bool safeBottom;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<DateTime?>(
      valueListenable: stale,
      builder: (context, at, _) {
        if (at == null) return const SizedBox.shrink();
        final when = DateFormat(sameDay(at, clock()) ? 'HH:mm' : 'd MMMM HH:mm', 'tr_TR').format(at);
        final card = Semantics(
          liveRegion: true,
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Material(
                  color: cs.errorContainer,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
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
            ),
          ),
        );
        final sized = MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child: card);
        return safeBottom ? SafeArea(top: false, child: sized) : sized;
      },
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error});
  final Object error;
  @override
  Widget build(BuildContext context) =>
      EmptyState(icon: Icons.wifi_off_rounded, title: 'Bağlantı kurulamadı', text: trError(error));
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, this.icon, required this.title, this.text, this.action});

  /// Verilmezse sönük pencere çizilir.
  final IconData? icon;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
            if (icon == null)
              const LampWindow(lit: false, width: 54)
            else
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(color: cs.soft, borderRadius: BorderRadius.circular(20)),
                child: Icon(icon, size: 30, color: cs.onSurface),
              ),
            const SizedBox(height: 4),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            if (text != null)
              Text(text!, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
            if (action != null) Padding(padding: const EdgeInsets.only(top: 10), child: action),
          ]),
        ),
      ),
    );
  }
}

/// Yüklenirken nabız gibi atan satırlar.
class SkeletonRows extends StatefulWidget {
  const SkeletonRows({super.key, this.count = 5});
  final int count;
  @override
  State<SkeletonRows> createState() => _SkeletonRowsState();
}

class _SkeletonRowsState extends State<SkeletonRows> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  @override
  void initState() {
    super.initState();
    if (!calmMotion) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget bar(double w, double h) => Container(
        width: w, height: h, decoration: BoxDecoration(color: cs.soft, borderRadius: BorderRadius.circular(7)));
    return Semantics(
      label: 'Yükleniyor',
      child: FadeTransition(
        opacity: Tween(begin: 0.55, end: 1.0).animate(_c),
        child: Column(children: [
          for (var i = 0; i < widget.count; i++)
            Container(
              margin: EdgeInsets.only(bottom: i.isOdd ? 22 : 2.5),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: cs.card, borderRadius: groupRadius(first: i.isEven, last: i.isOdd)),
              child: Row(spacing: 14, children: [
                bar(42, 48),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
                    FractionallySizedBox(widthFactor: 0.75 - (i % 3) * 0.12, child: bar(double.infinity, 14)),
                    bar(120, 12),
                  ]),
                ),
                bar(54, 48),
              ]),
            ),
        ]),
      ),
    );
  }
}

class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 5});
  final int count;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: SkeletonRows(count: count));
}

/// Bölüm başlığı.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing, this.top = 22});
  final String text;
  final Widget? trailing;
  final double top;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(6, top, 0, 8),
        child: Row(spacing: 8, children: [
          Expanded(
            child: Semantics(header: true, child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
          ),
          ?trailing,
        ]),
      );
}

/// Bağlı satırların köşeleri: grubun dışı yuvarlak, içi hafif kırık.
BorderRadius groupRadius({required bool first, required bool last}) => BorderRadius.vertical(
    top: Radius.circular(first ? 22 : 7), bottom: Radius.circular(last ? 22 : 7));

/// Ayar satırları gibi basit listeler için bağlı grup.
class GroupTile extends StatelessWidget {
  const GroupTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.first = true,
    this.last = true,
    this.color,
  });
  final Widget icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool first, last;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 2.5),
      child: Pressable(
        color: cs.card,
        radius: groupRadius(first: first, last: last),
        scale: 0.985,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Row(spacing: 14, children: [
            IconTheme(data: IconThemeData(color: color ?? cs.primary, size: 25), child: icon),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                Text(title,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color ?? cs.onSurface)),
                if (subtitle != null)
                  Text(subtitle!, style: TextStyle(fontSize: 14, height: 1.35, color: cs.onSurfaceVariant)),
              ]),
            ),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

void toast(BuildContext context, String text, {String? action, VoidCallback? onAction}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      duration: Duration(seconds: action == null ? 3 : 6),
      persist: false,
      action: action == null ? null : SnackBarAction(label: action, onPressed: onAction!),
    ));
}

// ============================================================ Pencereler

/// Bir bölümün penceresi: girildiyse yanar.
class LampWindow extends StatelessWidget {
  const LampWindow({super.key, required this.lit, this.width = 34});
  final bool lit;
  final double width;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SpringBuilder(
      target: lit ? 1 : 0,
      spring: Springs.normal,
      builder: (_, t, _) => CustomPaint(
        size: Size(width, width * 1.18),
        painter: _WindowPainter(t.clamp(0.0, 1.0), cs.soft, cs.onSurfaceVariant.withValues(alpha: 0.3), cs.isLight),
      ),
    );
  }
}

class _WindowPainter extends CustomPainter {
  _WindowPainter(this.t, this.off, this.bar, this.light);
  final double t;
  final Color off, bar;
  final bool light;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Radius.circular(s.width * 0.28), full = Offset.zero & s;
    if (t > 0) {
      canvas.drawRRect(RRect.fromRectAndRadius(full.inflate(3), Radius.circular(s.width * 0.34)),
          Paint()..color = lamp.withValues(alpha: (light ? 0.28 : 0.16) * t));
    }
    canvas.drawRRect(RRect.fromRectAndRadius(full, r), Paint()..color = Color.lerp(off, lamp, t)!);
    if (t > 0) {
      canvas.drawRRect(
          RRect.fromLTRBR(s.width * 0.13, s.height * 0.5, s.width * 0.87, s.height * 0.9, Radius.circular(s.width * 0.16)),
          Paint()..color = lampHot.withValues(alpha: 0.85 * t));
    }
    final line = Paint()
      ..strokeWidth = s.width * 0.055
      ..color = Color.lerp(bar, const Color(0x66A06A00), t)!;
    canvas.drawLine(Offset(s.width / 2, s.height * 0.08), Offset(s.width / 2, s.height * 0.92), line);
    canvas.drawLine(Offset(s.width * 0.1, s.height * 0.46), Offset(s.width * 0.9, s.height * 0.46), line);
  }

  @override
  bool shouldRepaint(_WindowPainter o) => o.t != t || o.off != off || o.bar != bar;
}

/// Nöbet türünü anlatan pencere: gece ay, gündüz güneş, icap telefon, mesai dışı akşam, 24 saat yazı.
class ShiftWindow extends StatelessWidget {
  const ShiftWindow(this.shift, {super.key, this.width = 42});
  final String shift;
  final double width;

  static IconData? iconOf(String s) => switch (s) {
        'Gece' => Icons.dark_mode_rounded,
        'Gündüz' => Icons.light_mode_rounded,
        'İcap' => Icons.phone_in_talk_rounded,
        'Mesai Dışı' => Icons.wb_twilight_rounded,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (bg, fg) = switch (shift) {
      'Gece' => (cs.isLight ? petrolDeep : const Color(0xFF06191F), const Color(0xFFFFE3A3)),
      'Gündüz' => (lamp, const Color(0xFF5A3C00)),
      'İcap' => (cs.primaryContainer, cs.isLight ? petrol : cs.onPrimaryContainer),
      'Mesai Dışı' => (const Color(0xFF5F4B70), const Color(0xFFFFD2AE)),
      _ => (const Color(0xFF0D4552), lamp),
    };
    final icon = iconOf(shift);
    return Semantics(
      label: shift,
      child: Container(
        width: width,
        height: width * 1.14,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(width * 0.31)),
        child: icon != null
            ? Icon(icon, color: fg, size: width * 0.54)
            : ExcludeSemantics(
                child: Text('24',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                        fontFamily: wide, fontWeight: FontWeight.w800, fontSize: width * 0.39, color: fg, height: 1)),
              ),
      ),
    );
  }
}

// ============================================================ Kişi

String _digits(String p) => p.replaceAll(RegExp(r'\D'), '');

/// Türkiye cep numarasını WhatsApp biçimine çevirir (05xx… » 905xx…).
String? _waNumber(String p) {
  var d = _digits(p);
  if (d.startsWith('0')) d = '9$d';
  if (d.length == 10 && d.startsWith('5')) d = '90$d';
  return d.length >= 11 ? d : null;
}

void _call(String phone) {
  HapticFeedback.mediumImpact();
  launchUrl(Uri(scheme: 'tel', path: _digits(phone)));
}

/// Ekranın altından gelen, kenarlardan ayrık tepsi.
Future<T?> showTray<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      elevation: 0,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x8C021820),
      constraints: const BoxConstraints(maxWidth: 580),
      sheetAnimationStyle:
          const AnimationStyle(duration: Duration(milliseconds: 380), reverseDuration: Duration(milliseconds: 220)),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        final mq = MediaQuery.of(ctx);
        final kb = mq.viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(8, 12, 8, kb > 0 ? kb + 8 : math.max(10, mq.viewPadding.bottom + 4)),
          child: Material(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(32),
            clipBehavior: Clip.antiAlias,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                margin: const EdgeInsets.fromLTRB(0, 10, 0, 6),
                width: 38,
                height: 4.5,
                decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(3)),
              ),
              Flexible(child: builder(ctx)),
            ]),
          ),
        );
      },
    );

/// Kişiye dokununca açılan iletişim tepsisi: Ara, SMS, WhatsApp, kopyala.
Future<void> showContactSheet(BuildContext context, Consultant c, {String? department}) {
  final wa = c.phone.isEmpty ? null : _waNumber(c.phone);
  return showTray(context, (ctx) {
    final cs = Theme.of(ctx).colorScheme;
    final t = Theme.of(ctx).textTheme;
    final upd = c.updatedAt == null ? '' : DateFormat('d MMMM HH:mm', 'tr_TR').format(c.updatedAt!);
    final number = c.phone.isNotEmpty ? formatPhone(c.phone) : c.extension;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(spacing: 14, children: [
          ShiftWindow(c.shiftType, width: 54),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Text(c.name, style: t.titleLarge),
              Text('${c.title}, ${_shiftPhrase(c.shiftType)}',
                  style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant, fontWeight: FontWeight.w500)),
              if (department != null)
                Text(department, style: TextStyle(fontSize: 15, color: cs.primary, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: number.isEmpty
              ? Text('Numara girilmemiş',
                  style: t.titleLarge?.copyWith(color: cs.onSurfaceVariant))
              : Text(number, style: t.displaySmall?.copyWith(fontSize: 34, fontFeatures: phoneFigures)),
        ),
        if (c.extension.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(c.phone.isEmpty ? 'Dahili / Bip' : 'Dahili / Bip: ${c.extension}',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant, fontFeatures: phoneFigures)),
          ),
        if (c.note.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(16)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
              Icon(Icons.sticky_note_2_rounded, size: 20, color: cs.primary),
              Expanded(child: Text(c.note, style: const TextStyle(fontSize: 15, height: 1.4))),
            ]),
          ),
        const SizedBox(height: 18),
        if (c.phone.isNotEmpty)
          KButton(
              label: 'Ara', icon: Icons.call_rounded, tone: KTone.call, height: 62, fontSize: 19, onTap: () => _call(c.phone)),
        const SizedBox(height: 8),
        if (number.isNotEmpty) Row(spacing: 3, children: [
          if (c.phone.isNotEmpty)
            _TrayAction(Icons.sms_rounded, 'SMS', first: true,
                onTap: () => launchUrl(Uri(scheme: 'sms', path: _digits(c.phone)))),
          if (wa != null)
            _TrayAction(Icons.chat_rounded, 'WhatsApp',
                onTap: () => launchUrl(Uri.parse('https://wa.me/$wa'), mode: LaunchMode.externalApplication)),
          _TrayAction(Icons.content_copy_rounded, 'Kopyala', first: c.phone.isEmpty, last: true, onTap: () {
            Clipboard.setData(ClipboardData(text: number));
            Navigator.pop(ctx);
            toast(context, '$number kopyalandı');
          }),
        ]),
        if (c.updatedBy.isNotEmpty || upd.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
                '${c.updatedBy.isEmpty ? 'Son güncelleme' : '${c.updatedBy} girdi'}${upd.isEmpty ? '' : ', $upd'}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
          ),
      ]),
    );
  });
}

String _shiftPhrase(String s) => switch (s) {
      'Gece' => 'gece nöbeti',
      'Gündüz' => 'gündüz nöbeti',
      'İcap' => 'icap nöbeti',
      'Mesai Dışı' => 'mesai dışı nöbet',
      _ => '24 saat nöbet',
    };

class _TrayAction extends StatelessWidget {
  const _TrayAction(this.icon, this.label, {required this.onTap, this.first = false, this.last = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool first, last;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Pressable(
        color: cs.primaryContainer,
        ink: cs.onPrimaryContainer,
        radius: BorderRadius.horizontal(
            left: Radius.circular(first ? 20 : 8), right: Radius.circular(last ? 20 : 8)),
        pressedRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
            Icon(icon, size: 23, color: cs.onPrimaryContainer),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: cs.onPrimaryContainer)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Tek bir konsültan satırı: nöbet türü, ad, numara ve Ara düğmesi. Dokununca iletişim tepsisi açılır.
class ConsultantRow extends StatelessWidget {
  const ConsultantRow({
    super.key,
    required this.c,
    this.first = true,
    this.last = true,
    this.department,
    this.sub,
    this.onStar,
    this.starred = false,
    this.trailing,
    this.onTap,
    this.showMeta = false,
    this.pinnedUntil,
  });

  /// Sabit konsültansa serinin son günü.
  final DateTime? pinnedUntil;
  final Consultant c;
  final bool first, last;

  /// İletişim tepsisinde yazacak bölüm adı.
  final String? department;

  /// Satırın üstünde yazan yan dal adı ve sabitleme yıldızı.
  final String? sub;
  final VoidCallback? onStar;
  final bool starred;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showMeta;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final number =
        TextStyle(fontSize: 15.5, color: cs.onSurface, fontWeight: FontWeight.w600, fontFeatures: phoneFigures);
    final quiet = TextStyle(
        fontSize: 14.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600, fontFeatures: phoneFigures);
    final upd = c.updatedAt == null ? '' : DateFormat('d MMM HH:mm', 'tr_TR').format(c.updatedAt!);

    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 2.5),
      child: Pressable(
        color: cs.card,
        radius: groupRadius(first: first, last: last),
        scale: 0.985,
        onTap: onTap ?? () => showContactSheet(context, c, department: department),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (sub != null) SubLabel(sub!, starred: starred, onStar: onStar),
          Padding(
            padding: EdgeInsets.fromLTRB(12, sub == null ? 11 : 2, 12, 11),
            child: Row(spacing: 12, children: [
              ShiftWindow(c.shiftType),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 1, children: [
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: '${c.title} ',
                          style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w500)),
                      TextSpan(text: c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                    style: const TextStyle(fontSize: 16, height: 1.3),
                  ),
                  Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    if (c.phone.isNotEmpty)
                      FittedBox(fit: BoxFit.scaleDown, child: Text(formatPhone(c.phone), maxLines: 1, style: number)),
                    if (c.extension.isNotEmpty)
                      Text('Dahili ${c.extension}', style: c.phone.isEmpty ? number : quiet),
                    if (c.phone.isEmpty && c.extension.isEmpty) Text('Numara girilmemiş', style: quiet),
                    if (c.shiftType != '24 Saat') ExcludeSemantics(child: Text(c.shiftType, style: quiet)),
                  ]),
                  if (pinnedUntil != null)
                    Text('${DateFormat('d MMMM', 'tr_TR').format(pinnedUntil!)} gününe kadar sabit',
                        style: TextStyle(fontSize: 14, height: 1.35, color: cs.primary, fontWeight: FontWeight.w700)),
                  if (c.note.isNotEmpty)
                    Text(c.note, style: TextStyle(fontSize: 14, height: 1.35, color: cs.onSurfaceVariant)),
                  if (showMeta && (c.updatedBy.isNotEmpty || upd.isNotEmpty))
                    Text([if (c.updatedBy.isNotEmpty) '${c.updatedBy} girdi', if (upd.isNotEmpty) upd].join(', '),
                        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                ]),
              ),
              if (trailing != null)
                trailing!
              else if (c.phone.isNotEmpty)
                Pressable(
                  color: cs.call,
                  ink: Colors.white,
                  label: '${c.name} ara',
                  scale: 0.88,
                  radius: BorderRadius.circular(17),
                  pressedRadius: BorderRadius.circular(27),
                  onTap: () => _call(c.phone),
                  child: const SizedBox(
                      width: 54, height: 48, child: Icon(Icons.call_rounded, color: Colors.white, size: 25)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Grubun içinde yan dalın adı ve yıldızı.
class SubLabel extends StatelessWidget {
  const SubLabel(this.name, {super.key, this.starred = false, this.onStar});
  final String name;
  final bool starred;
  final VoidCallback? onStar;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 6, 0),
        child: Row(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(name,
                  style: TextStyle(
                      fontSize: 14.5, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
            ),
          ),
          if (onStar != null) StarButton(name: name, on: starred, onTap: onStar!),
        ]),
      );
}

/// Bölümü en üste sabitleyen yıldız; açılınca zıplar.
class StarButton extends StatelessWidget {
  const StarButton({super.key, required this.name, required this.on, required this.onTap});
  final String name;
  final bool on;
  final VoidCallback onTap;

  static VoidCallback toggle(String id) => () {
        HapticFeedback.selectionClick();
        toggleFavorite(id);
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SpringBuilder(
      target: on ? 1 : 0,
      spring: Springs.fast,
      builder: (_, t, _) => Transform.rotate(
        angle: math.sin(t.clamp(0.0, 1.0) * math.pi) * -0.5,
        child: IconTile(
          icon: on ? Icons.star_rounded : Icons.star_outline_rounded,
          label: on ? '$name: sabitlemeyi kaldır' : '$name: en üste sabitle',
          ink: on ? cs.star : cs.onSurfaceVariant,
          iconSize: 25 + 2 * t,
          onTap: onTap,
        ),
      ),
    );
  }
}
