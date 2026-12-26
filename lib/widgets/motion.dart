import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// Telefon ayarlarında "animasyonları azalt" açıksa hareketler atlanır.
bool get calmMotion => WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;

/// Yay ayarları: küçük parçalar hızlı, ekran boyu hareketler yavaş.
abstract final class Springs {
  static final fast = SpringDescription.withDampingRatio(mass: 1, stiffness: 800, ratio: 0.6);
  static final normal = SpringDescription.withDampingRatio(mass: 1, stiffness: 380, ratio: 0.8);
  static final slow = SpringDescription.withDampingRatio(mass: 1, stiffness: 200, ratio: 0.8);
}

/// Hedef değişince değeri yayla oraya taşır; hareket yarıda kesilirse hızını korur.
class SpringBuilder extends StatefulWidget {
  const SpringBuilder({super.key, required this.target, required this.builder, this.spring, this.from, this.child});
  final double target;
  final double? from;
  final SpringDescription? spring;
  final ValueWidgetBuilder<double> builder;
  final Widget? child;

  @override
  State<SpringBuilder> createState() => _SpringBuilderState();
}

class _SpringBuilderState extends State<SpringBuilder> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController.unbounded(vsync: this, value: calmMotion ? widget.target : widget.from ?? widget.target);

  @override
  void initState() {
    super.initState();
    if (_c.value != widget.target) _run();
  }

  @override
  void didUpdateWidget(SpringBuilder old) {
    super.didUpdateWidget(old);
    if (old.target != widget.target) _run();
  }

  void _run() {
    if (calmMotion) {
      _c.value = widget.target;
      return;
    }
    _c.animateWith(SpringSimulation(widget.spring ?? Springs.normal, _c.value, widget.target, _c.velocity,
        snapToEnd: true));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) => widget.builder(context, _c.value, child),
        child: widget.child,
      );
}

/// Dokununca yaylanıp köşeleri değişen yüzey. Bütün düğmelerin ve satırların temeli.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    required this.color,
    this.radius = const BorderRadius.all(Radius.circular(18)),
    this.pressedRadius,
    this.scale = 0.96,
    this.ink,
    this.label,
    this.selected,
    this.tooltip,
    this.elevation = 0,
  });
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final BorderRadius radius;
  final BorderRadius? pressedRadius;
  final double scale;
  final Color? ink;
  final String? label;
  final bool? selected;
  final String? tooltip;
  final double elevation;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  final _since = Stopwatch();

  void _press(bool v) {
    if (v) {
      _since
        ..reset()
        ..start();
      if (!_down) setState(() => _down = true);
      return;
    }
    // Çok kısa dokunuşlarda da basış görülsün.
    final left = 120 - _since.elapsedMilliseconds;
    if (left <= 0) {
      if (_down) setState(() => _down = false);
    } else {
      Future.delayed(Duration(milliseconds: left), () {
        if (mounted && _down) setState(() => _down = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ink = widget.ink ?? Theme.of(context).colorScheme.onSurface;
    Widget w = SpringBuilder(
      target: _down ? 1 : 0,
      spring: Springs.fast,
      builder: (_, t, child) => Transform.scale(
        scale: 1 - (1 - widget.scale) * t,
        child: Material(
          color: widget.color,
          elevation: widget.elevation,
          shadowColor: const Color(0x99031E26),
          borderRadius: BorderRadius.lerp(widget.radius, widget.pressedRadius ?? widget.radius, t.clamp(0.0, 1.0)),
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      ),
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: widget.onTap == null ? null : _press,
        splashColor: ink.withValues(alpha: 0.12),
        highlightColor: ink.withValues(alpha: 0.05),
        hoverColor: ink.withValues(alpha: 0.05),
        focusColor: ink.withValues(alpha: 0.18),
        child: widget.child,
      ),
    );
    if (widget.label != null || widget.selected != null) {
      w = Semantics(
        button: true,
        label: widget.label,
        selected: widget.selected,
        excludeSemantics: widget.label != null,
        onTap: widget.label != null ? widget.onTap : null,
        child: w,
      );
    }
    return widget.tooltip == null ? w : Tooltip(message: widget.tooltip!, excludeFromSemantics: true, child: w);
  }
}

/// Listenin içeriği, gün ya da sekme değişince gidilen yönden kayarak gelir.
mixin EnterMotion<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  late final AnimationController enter =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 340), value: 1);
  int _dir = 1;

  void playEnter(int direction) {
    _dir = direction;
    if (calmMotion) return;
    enter.forward(from: 0);
  }

  Widget entering(Widget child) => AnimatedBuilder(
        animation: enter,
        child: child,
        builder: (_, child) {
          final v = Curves.easeOutCubic.transform(enter.value);
          if (v >= 1) return child!;
          // Yalnızca kayar; satır satır saydamlık ekran kartını boşuna yorar.
          return Transform.translate(offset: Offset(_dir * 56 * (1 - v), 0), child: child);
        },
      );

  @override
  void dispose() {
    enter.dispose();
    super.dispose();
  }
}

/// Dokunulan satır büyüyerek yeni sayfaya dönüşür; geri dönünce satıra küçülür.
class ExpandRoute<T> extends PageRouteBuilder<T> {
  ExpandRoute({required Rect from, required Color color, required WidgetBuilder builder, double radius = 22})
      : super(
          transitionDuration: const Duration(milliseconds: 460),
          reverseTransitionDuration: const Duration(milliseconds: 340),
          pageBuilder: (c, _, _) => builder(c),
          transitionsBuilder: (context, a, _, child) {
            if (calmMotion) return FadeTransition(opacity: a, child: child);
            return AnimatedBuilder(
              animation: a,
              child: child,
              builder: (context, child) {
                if (a.isCompleted) return child!;
                final full = Offset.zero & MediaQuery.sizeOf(context);
                final t = Curves.easeInOutCubicEmphasized.transform(a.value);
                final r = Rect.lerp(from, full, t)!;
                return Stack(children: [
                  Positioned.fill(child: ColoredBox(color: Color.fromRGBO(3, 22, 28, 0.32 * t))),
                  Positioned.fromRect(
                    rect: r,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius * (1 - t)),
                      child: ColoredBox(
                        color: color,
                        child: Opacity(
                          opacity: (t * 2.2 - 0.1).clamp(0.0, 1.0),
                          child: OverflowBox(
                            alignment: Alignment.topCenter,
                            minWidth: full.width,
                            maxWidth: full.width,
                            minHeight: full.height,
                            maxHeight: full.height,
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                ]);
              },
            );
          },
        );

  /// Satırın ekrandaki yeri.
  static Rect rectOf(BuildContext context) {
    final box = context.findRenderObject()! as RenderBox;
    final nav = Navigator.of(context).context.findRenderObject();
    return box.localToGlobal(Offset.zero, ancestor: nav) & box.size;
  }
}
