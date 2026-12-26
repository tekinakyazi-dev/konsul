import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'motion.dart';
import 'scene.dart';

// ============================================================ Düğme

enum KTone { primary, tonal, call, danger, sky }

/// Kaydetme gibi işlerde düğmenin durumu: bitince pencere gibi yanar.
enum KState { idle, busy, done }

class KButton extends StatelessWidget {
  const KButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.leading,
    this.tone = KTone.primary,
    this.state = KState.idle,
    this.height = 54,
    this.start = false,
    this.fontSize = 16,
    this.note,
  });
  final String label;

  /// Yazının üstündeki küçük açıklama.
  final String? note;
  final VoidCallback? onTap;
  final IconData? icon;
  final Widget? leading;
  final KTone tone;
  final KState state;
  final double height;

  /// Yazı ortada değil başta dursun.
  final bool start;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    var (bg, fg) = switch (tone) {
      KTone.primary => (cs.primary, cs.onPrimary),
      KTone.tonal => (cs.primaryContainer, cs.onPrimaryContainer),
      KTone.call => (cs.call, Colors.white),
      KTone.danger => (cs.errorContainer, cs.onErrorContainer),
      KTone.sky => (Colors.white.withValues(alpha: 0.2), Colors.white),
    };
    if (state == KState.done) {
      bg = lamp;
      fg = lampInk;
    }
    final enabled = onTap != null && state == KState.idle;
    final r = height / 2.9;

    final content = Row(
      mainAxisAlignment: start ? MainAxisAlignment.start : MainAxisAlignment.center,
      spacing: 10,
      children: [
        if (state == KState.busy)
          SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6, color: fg))
        else if (state == KState.done)
          SpringBuilder(
            target: 1,
            from: 0.2,
            spring: Springs.fast,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Icon(Icons.check_rounded, color: fg, size: 26),
          )
        else if (leading != null)
          leading!
        else if (icon != null)
          Icon(icon, color: fg, size: 22),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: start ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              if (note != null)
                Text(note!, style: TextStyle(color: fg, fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.25)),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: start ? TextAlign.start : TextAlign.center,
                style: TextStyle(color: fg, fontSize: fontSize, fontWeight: FontWeight.w700, height: 1.2),
              ),
            ],
          ),
        ),
      ],
    );

    return Opacity(
      opacity: onTap == null && state == KState.idle ? 0.5 : 1,
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: bg),
        duration: calmMotion ? Duration.zero : const Duration(milliseconds: 180),
        builder: (_, c, child) => Pressable(
          color: c!,
          ink: fg,
          radius: BorderRadius.circular(state == KState.idle ? r : height / 2),
          pressedRadius: BorderRadius.circular(height / 2),
          onTap: enabled
              ? () {
                  HapticFeedback.lightImpact();
                  onTap!();
                }
              : null,
          child: child!,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: content),
        ),
      ),
    );
  }
}

/// Yalnızca simgeli, kare-yuvarlak düğme.
class IconTile extends StatelessWidget {
  const IconTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.ink,
    this.size = 48,
    this.iconSize = 24,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final Color? ink;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = ink ?? cs.onSurfaceVariant;
    return Pressable(
      color: color ?? Colors.transparent,
      ink: fg,
      label: label,
      tooltip: label,
      scale: 0.9,
      radius: BorderRadius.circular(size * 0.35),
      pressedRadius: BorderRadius.circular(size / 2),
      onTap: onTap,
      child: SizedBox(width: size, height: size, child: Icon(icon, color: fg, size: iconSize)),
    );
  }
}

// ============================================================ Bağlı düğme grubu

/// Yan yana seçenekler; seçilen parça genişler, köşeleri yuvarlanır, komşuları daralır.
class SegmentGroup<T> extends StatelessWidget {
  const SegmentGroup({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.icons,
    this.onDark = false,
    this.height = 48,
  });
  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;
  final List<IconData>? icons;

  /// Koyu başlık zemininde duruyorsa.
  final bool onDark;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (offBg, offFg, onBg, onFg) = onDark
        ? (Colors.white.withValues(alpha: 0.14), Colors.white, lamp, lampInk)
        : (cs.soft, cs.onSurface, cs.primary, cs.onPrimary);
    final full = Radius.circular(height / 2);
    const small = Radius.circular(10);
    return Row(spacing: 3, children: [
      for (final (i, (v, label)) in items.indexed)
        SpringBuilder(
          target: v == value ? 1 : 0,
          spring: Springs.normal,
          builder: (context, t, _) {
            final c = t.clamp(0.0, 1.0);
            final off = BorderRadius.horizontal(
                left: i == 0 ? full : small, right: i == items.length - 1 ? full : small);
            return Expanded(
              flex: (1000 * (1 + 0.24 * t)).round(),
              child: Pressable(
                color: Color.lerp(offBg, onBg, c)!,
                ink: Color.lerp(offFg, onFg, c),
                selected: v == value,
                scale: 0.97,
                radius: BorderRadius.lerp(off, BorderRadius.all(full), c)!,
                pressedRadius: BorderRadius.all(full),
                onTap: () {
                  if (v == value) return;
                  HapticFeedback.selectionClick();
                  onChanged(v);
                },
                child: Container(
                  constraints: BoxConstraints(minHeight: height),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
                      if (icons != null) Icon(icons![i], size: 20, color: Color.lerp(offFg, onFg, c)),
                      Text(label,
                          maxLines: 1,
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: v == value ? FontWeight.w700 : FontWeight.w600,
                              color: Color.lerp(offFg, onFg, c))),
                    ]),
                  ),
                ),
              ),
            );
          },
        ),
    ]);
  }
}

// ============================================================ Menü

/// Ana menü: telefonda altta yüzen çubuk, geniş ekranda yan sütun.
/// Bulunulan sekme yanan pencere gibi sarıdır; yazılar her zaman görünür.
class KNav extends StatelessWidget {
  const KNav({super.key, required this.index, required this.onTap, this.badge = 0, this.vertical = false});
  final int index;
  final ValueChanged<int> onTap;

  /// Profil sekmesinde gösterilen sayı (onay bekleyen üyeler).
  final int badge;
  final bool vertical;

  static const labels = ['Güncel', 'Giriş', 'Pano', 'Profil'];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final n = labels.length;
    final ground = cs.isLight ? petrolInk : const Color(0xFF12323B);

    Widget item(int i) => SpringBuilder(
          target: i == index ? 1 : 0,
          spring: Springs.normal,
          builder: (context, t, _) {
            final c = Color.lerp(const Color(0xFFCFE3E5), lampInk, t.clamp(0.0, 1.0))!;
            return Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 3, children: [
              Badge(
                isLabelVisible: i == n - 1 && badge > 0,
                backgroundColor: const Color(0xFFE2483D),
                textColor: Colors.white,
                label: Text('$badge'),
                child: CustomPaint(size: const Size.square(24), painter: _NavGlyph(i, t, c)),
              ),
              Text(labels[i],
                  maxLines: 1,
                  style: TextStyle(
                      color: c, fontSize: 12.5, height: 1.15, fontWeight: i == index ? FontWeight.w700 : FontWeight.w600)),
            ]);
          },
        );

    Widget cells(double extent, double cross) => Stack(children: [
          // Sarı pencere: önde giden kenar hızlı, arkadaki yavaş; yaylanarak uzar.
          SpringBuilder(
            target: index.toDouble(),
            spring: Springs.normal,
            builder: (_, a, _) => SpringBuilder(
              target: index.toDouble(),
              spring: Springs.slow,
              builder: (_, b, _) {
                final lo = a < b ? a : b, hi = a < b ? b : a;
                final from = lo * extent, size = (hi - lo + 1) * extent;
                return Positioned(
                  left: vertical ? 0 : from,
                  top: vertical ? from : 0,
                  width: vertical ? cross : size,
                  height: vertical ? size : cross,
                  child: const DecoratedBox(
                      decoration: BoxDecoration(color: lamp, borderRadius: BorderRadius.all(Radius.circular(19)))),
                );
              },
            ),
          ),
          for (var i = 0; i < n; i++)
            Positioned(
              left: vertical ? 0 : i * extent,
              top: vertical ? i * extent : 0,
              width: vertical ? cross : extent,
              height: vertical ? extent : cross,
              child: Semantics(
                selected: i == index,
                button: true,
                child: Pressable(
                  color: Colors.transparent,
                  ink: i == index ? lampInk : Colors.white,
                  radius: BorderRadius.circular(19),
                  scale: 0.92,
                  onTap: () => onTap(i),
                  child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.25, child: item(i)),
                ),
              ),
            ),
        ]);

    if (vertical) {
      return Container(
        width: 104,
        color: ground,
        padding: const EdgeInsets.fromLTRB(9, 20, 9, 20),
        child: Column(spacing: 28, children: [
          const KonsulMark(size: 60, tile: null),
          SizedBox(height: 74.0 * n, child: cells(74, 86)),
        ]),
      );
    }
    return Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: ground,
              borderRadius: BorderRadius.circular(26),
              boxShadow: const [BoxShadow(color: Color(0x52031E26), blurRadius: 28, offset: Offset(0, 10))],
            ),
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: LayoutBuilder(
                builder: (_, c) => SizedBox(height: 56, child: cells(c.maxWidth / n, 56)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Seçilince canlanan menü simgeleri: pencereler yanar, artı döner, sütunlar uzar, kişi doğrulur.
class _NavGlyph extends CustomPainter {
  _NavGlyph(this.kind, this.t, this.color);
  final int kind;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final c = t.clamp(0.0, 1.0);
    RRect box(double l, double t, double r, double b, double rad) => RRect.fromLTRBR(l, t, r, b, Radius.circular(rad));
    switch (kind) {
      case 0:
        canvas.drawRRect(box(5, 3, 19, 21, 3.2), line);
        final cells = [const Offset(9.4, 7.8), const Offset(14.6, 7.8), const Offset(9.4, 12.2), const Offset(14.6, 12.2)];
        for (final (i, o) in cells.indexed) {
          final on = ((t * 1.8) - i * 0.26).clamp(0.0, 1.0);
          final h = 1 + on * 0.75;
          canvas.drawRRect(box(o.dx - 1.25, o.dy - h, o.dx + 1.25, o.dy + h, 0.7), Paint()..color = color);
        }
        canvas.drawPath(
            Path()
              ..moveTo(10.4, 21)
              ..lineTo(10.4, 17.4)
              ..lineTo(13.6, 17.4)
              ..lineTo(13.6, 21),
            line);
      case 1:
        canvas.drawRRect(box(3.6, 3.6, 20.4, 20.4, 5 + 3.4 * c), line);
        canvas.save();
        canvas.translate(12, 12);
        canvas.rotate(t * 1.5708);
        final a = 3.6 + 0.6 * c;
        canvas.drawLine(Offset(0, -a), Offset(0, a), line);
        canvas.drawLine(Offset(-a, 0), Offset(a, 0), line);
        canvas.restore();
      case 2:
        final bar = Paint()
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round
          ..color = color;
        for (final (x, low, high) in const [(5.6, 5.0, 8.5), (12.0, 12.0, 16.0), (18.4, 8.0, 12.0)]) {
          canvas.drawLine(Offset(x, 20), Offset(x, 20 - (low + (high - low) * t)), bar);
        }
      default:
        final up = -0.8 * t;
        canvas.drawCircle(Offset(12, 8 + up), 4, line);
        canvas.drawCircle(Offset(12, 8 + up), 4, Paint()..color = color.withValues(alpha: c));
        final body = Path()
          ..moveTo(4.6, 20.4)
          ..cubicTo(5.4, 16.6, 8.4, 15, 12, 15)
          ..cubicTo(15.6, 15, 18.6, 16.6, 19.4, 20.4);
        canvas.drawPath(body, Paint()..color = color.withValues(alpha: c));
        canvas.drawPath(body, line);
    }
  }

  @override
  bool shouldRepaint(_NavGlyph o) => o.t != t || o.color != color || o.kind != kind;
}
