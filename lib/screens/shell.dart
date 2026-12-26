import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../util.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/scene.dart';
import 'board_page.dart';
import 'manage_page.dart';
import 'profile_page.dart';
import 'stats_page.dart';

/// Ana iskelet: telefonda altta yüzen menü, geniş ekranda (web) yan menü.
///  - Güncel: nöbetçi konsültanları görme (yalnızca okuma)
///  - Giriş: konsültan ekleme / düzenleme
///  - Pano: özet ve grafikler
///  - Profil: hesap, tema, yönetici işlemleri
/// Sekmeler aynı sahneye bakar: sekme değişince içerik belirir, kamera kayar.
class Shell extends StatefulWidget {
  const Shell({super.key, required this.me});
  final Profile me;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int _tab = 0, _prev = 0;
  DateTime _date = currentShiftDate();

  /// Güncel nöbete bakılıyor; saat 08:00'de liste kendiliğinden yeni nöbete geçer.
  bool _follow = true;
  Stream<List<Profile>>? _members;
  final _stale = ValueNotifier<DateTime?>(null);
  final _scroll = List.generate(4, (_) => ScrollController());
  late final AnimationController _swap =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 280), value: 1);
  Timer? _clock;
  Size? _size;

  @override
  void initState() {
    super.initState();
    if (widget.me.isAdmin) _members = Repo.instance.allProfiles();
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(seconds: 30), (_) => _tick());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    _swap.dispose();
    _stale.dispose();
    for (final s in _scroll) {
      s.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  /// Saat ilerledikçe güneş/ay yerini alır, devir süresi yenilenir.
  void _tick() {
    if (!mounted) return;
    final cur = currentShiftDate();
    if (_follow && !sameDay(cur, _date)) return _setDate(cur);
    setState(() {});
    final cam = SceneScope.of(context).camera;
    final v = _view();
    if (v == null) return;
    cam.home = v;
    if (!cam.moving && cam.view.focus == 0) cam.jump(v);
  }

  SceneView? _view() {
    final s = _size;
    if (s == null) return null;
    final h = sceneHour(_date);
    return switch (_tab) {
      0 => SceneView.board(s, h),
      1 => SceneView.manage(s, h),
      2 => SceneView.stats(s, h),
      _ => SceneView.profile(s, h, SceneScope.of(context).lights),
    };
  }

  void _aim({Duration? duration}) {
    final cam = SceneScope.of(context).camera, v = _view();
    if (v == null) return;
    cam.home = v;
    cam.go(v, duration: duration ?? const Duration(milliseconds: 620));
  }

  void _setDate(DateTime d) {
    setState(() {
      _date = DateTime(d.year, d.month, d.day);
      _follow = sameDay(_date, currentShiftDate());
    });
    _aim(duration: const Duration(milliseconds: 820));
  }

  void _go(int i) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (i == _tab) {
      final s = _scroll[i];
      if (s.hasClients && s.offset > 0) {
        s.animateTo(0, duration: const Duration(milliseconds: 420), curve: Curves.easeInOutCubicEmphasized);
      }
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _prev = _tab;
      _tab = i;
    });
    calmMotion ? _swap.value = 1 : _swap.forward(from: 0);
    _aim();
  }

  /// Ekran boyutu ilk belirdiğinde ya da değiştiğinde kamerayı yerleştirir.
  void _measure(Size s, {required bool wide}) {
    if (s.isEmpty || _size == s) return; // Android ilk karede boyutu sıfır bildirebilir
    final first = _size == null;
    _size = s;
    final v = _view()!;
    if (first) return settleScene(context, v, left: wide ? 104 : 0);
    final cam = SceneScope.of(context).camera..home = v;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) cam.jump(_view()!);
    });
  }

  static const _wideFrom = 900.0;

  Widget _pages(int pending) {
    final pages = [
      BoardPage(date: _date, onDate: _setDate, stale: _stale, scroll: _scroll[0]),
      ManagePage(date: _date, onDate: _setDate, stale: _stale, scroll: _scroll[1]),
      StatsPage(scroll: _scroll[2]),
      ProfilePage(me: widget.me, pending: pending, scroll: _scroll[3]),
    ];
    return AnimatedBuilder(
      animation: _swap,
      builder: (context, _) => Stack(fit: StackFit.expand, children: [
        for (final (i, p) in pages.indexed)
          Offstage(
            offstage: i != _tab && !(_swap.isAnimating && i == _prev),
            child: TickerMode(
              enabled: i == _tab,
              child: TabVisible(
                visible: i == _tab,
                direction: _tab > _prev ? 1 : -1,
                child: Opacity(
                  // Üstteki sayfa belirir ya da kaybolur; sahne ikisinde de aynı olduğu için yerinde durur.
                  opacity: !_swap.isAnimating || i < (_tab > _prev ? _tab : _prev)
                      ? 1
                      : (i == _tab ? _swap.value : 1 - _swap.value),
                  child: ColoredBox(color: Theme.of(context).colorScheme.surface, child: p),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Profile>>(
      stream: _members,
      builder: (context, snap) {
        final pending = (snap.data ?? []).where((p) => p.status == 'pending').length;
        return PopScope(
          // Android geri tuşu önce Güncel sekmesine döner.
          canPop: _tab == 0,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) _go(0);
          },
          child: LayoutBuilder(builder: (context, c) {
            final wide = c.maxWidth >= _wideFrom;
            _measure(Size(wide ? c.maxWidth - 104 : c.maxWidth, c.maxHeight), wide: wide);
            final body = _pages(pending);
            if (wide) {
              return Scaffold(
                body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  KNav(index: _tab, onTap: _go, badge: pending, vertical: true),
                  Expanded(
                    child: Column(children: [
                      Expanded(child: body),
                      StaleBanner(stale: _stale, safeBottom: true),
                    ]),
                  ),
                ]),
              );
            }
            return Scaffold(
              extendBody: true,
              body: body,
              bottomNavigationBar: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  StaleBanner(stale: _stale),
                  KNav(index: _tab, onTap: _go, badge: pending),
                ]),
              ),
            );
          }),
        );
      },
    );
  }
}
