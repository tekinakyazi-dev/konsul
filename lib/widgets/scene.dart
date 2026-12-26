import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../theme.dart';
import '../util.dart';
import 'motion.dart';

/// Uygulamanın tek dünyası: her penceresi bir bölüm olan hastane ve nöbetin saatine göre
/// değişen gökyüzü. Bölüm girilince penceresi yanar. Sekmeler ve sayfalar aynı sahneye
/// başka yerden bakar; geçişlerde kamera kayar.

// ============================================================ Kamera

@immutable
class SceneView {
  const SceneView({
    this.x = 0,
    this.y = 0,
    this.zoom = 1,
    required this.sky,
    required this.hour,
    this.arc = 0,
    this.focus = 0,
    this.mark = 0,
    this.wait = 0,
    this.extent = 0,
  });

  final double x, y, zoom;

  /// Başlığın gökyüzü kısmının yüksekliği (durum çubuğu hariç).
  final double sky;

  /// Kesintisiz saat: 24'ü aşabilir, böylece gün değişince zaman akar.
  final double hour;

  /// Güneşin/ayın izlediği nöbet yayının görünürlüğü.
  final double arc;

  /// 1: seçili pencere dışındakiler soluklaşır (bölüm sayfası).
  final double focus;

  /// 1: yalnızca açılış işareti görünür (artı biçiminde yanan beş pencere).
  final double mark;

  /// 1: veri beklenirken pencereler nöbetleşe yanıp söner.
  final double wait;

  /// Açılış örtüsünün alt kenarı.
  final double extent;

  SceneView copyWith({double? x, double? hour, double? sky, double? extent}) => SceneView(
      x: x ?? this.x,
      y: y,
      zoom: zoom,
      sky: sky ?? this.sky,
      hour: hour ?? this.hour,
      arc: arc,
      focus: focus,
      mark: mark,
      wait: wait,
      extent: extent ?? this.extent);

  static SceneView lerp(SceneView a, SceneView b, double t) {
    double l(double p, double q) => p + (q - p) * t;
    return SceneView(
      x: l(a.x, b.x),
      y: l(a.y, b.y),
      zoom: a.zoom * math.pow(b.zoom / a.zoom, t).toDouble(),
      sky: l(a.sky, b.sky),
      hour: l(a.hour, b.hour),
      arc: l(a.arc, b.arc),
      focus: l(a.focus, b.focus),
      mark: l(a.mark, b.mark),
      wait: l(a.wait, b.wait),
      extent: l(a.extent, b.extent),
    );
  }

  // ---- Sekmelerin bakış açıları ----
  static double _sky(Size s, double v) => math.min(v, s.height * 0.32);
  static bool _big(Size s) => s.width >= 700;

  static SceneView board(Size s, double hour) {
    final z = _big(s) ? 0.72 : 0.46;
    return SceneView(x: _big(s) ? -s.width * 0.2 / z : 0, zoom: z, sky: _sky(s, _big(s) ? 200 : 168), hour: hour, arc: 1);
  }

  static SceneView manage(Size s, double hour) {
    final z = _big(s) ? 1.08 : (s.width / 412).clamp(0.82, 1.2);
    return SceneView(x: _big(s) ? -s.width * 0.2 / z : 0, zoom: z, sky: _sky(s, 250), hour: hour);
  }

  static SceneView stats(Size s, double hour) =>
      SceneView(x: -s.width * 0.21 / 0.52, zoom: 0.52, sky: _sky(s, 176), hour: hour);

  /// Hastanenin yanındaki sokak: ağaçlar, lambalar, tepeler.
  static SceneView profile(Size s, double hour, SceneLights lights) => _big(s)
      ? SceneView(x: -s.width * 0.24, zoom: 0.9, sky: _sky(s, 176), hour: hour)
      : SceneView(x: lights.halfWidth + 38, zoom: 1.25, sky: _sky(s, 176), hour: hour);

  static SceneView login(Size s, double hour) {
    final z = _big(s) ? 1.15 : (s.width / 412).clamp(0.82, 1.2);
    return SceneView(zoom: z, sky: math.min(300, s.height * 0.36), hour: hour);
  }

  /// Bölümün kendi penceresine yaklaşır.
  static SceneView window(Size s, double hour, SceneLights lights, String departmentId) {
    const z = 5.0;
    final at = lights.centerOf(departmentId) ?? lights.markCenter;
    final sky = _sky(s, 168);
    final right = _big(s) ? 0.5 + math.min(0.3, 340 / s.width) : 0.81;
    return SceneView(
        x: at.dx - (right - 0.5) * s.width / z, y: at.dy + sky * 0.42 / z, zoom: z, sky: sky, hour: hour, focus: 1);
  }
}

class SceneCamera extends ChangeNotifier {
  SceneCamera(TickerProvider vsync) {
    _c = AnimationController(vsync: vsync, value: 1)..addListener(_tick);
  }

  late final AnimationController _c;
  static const _start = SceneView(sky: 168, hour: 21);
  SceneView _a = _start, _b = _start;
  SceneView view = _start;

  /// Açık sekmenin bakış açısı; bölüm sayfasından dönünce buraya gelinir.
  SceneView? home;
  Future<void> goHome() => home == null ? Future.value() : go(home!);
  Curve _curve = Curves.linear;

  bool get moving => _c.isAnimating;

  void _tick() {
    view = SceneView.lerp(_a, _b, _curve.transform(_c.value));
    notifyListeners();
  }

  /// İlk kare için, dinleyenlere haber vermeden.
  void prime(SceneView v) {
    _c.stop();
    _a = _b = view = v;
  }

  void jump(SceneView v) {
    prime(v);
    notifyListeners();
  }

  Future<void> go(SceneView v,
      {Duration duration = const Duration(milliseconds: 620),
      Curve curve = Curves.easeInOutCubicEmphasized}) async {
    if (calmMotion) return jump(v);
    // Uzak bir tarihe atlanınca gökyüzü en çok bir gün döner; ışık titremez.
    var h = view.hour;
    final far = (v.hour - h).abs();
    if (far > 26) h += ((far - 26) / 24).ceil() * 24 * (v.hour - h).sign;
    _a = view.copyWith(hour: h);
    _b = v;
    _curve = curve;
    _c.duration = duration;
    try {
      await _c.forward(from: 0).orCancel;
    } on TickerCanceled {
      // Yeni bir hareket başladı.
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }
}

// ============================================================ Pencereler

/// İşaretin sönük köşe pencereleri (simge ve açılış resmiyle aynı renk).
const markDim = Color(0xFF1B4C58);

const _cellW = 17.0, _cellH = 19.0, _winW = 10.5, _winH = 12.5;

double _noise(num i) {
  final x = math.sin(i * 127.1 + 311.7) * 43758.5453;
  return x - x.floorToDouble();
}

/// Bir kategorinin binası: her pencere bir bölüm.
class WindowBlock {
  WindowBlock(this.ids, this.cols, this.rows);
  final List<String> ids;
  final int cols, rows;
  double x = 0;
  double get w => cols * _cellW + 13;
  double get h => rows * _cellH + 17;

  Offset center(int i) =>
      Offset(x + 6.5 + (i % cols + 0.5) * _cellW, -(8 + (i ~/ cols) * _cellH + _winH / 2 + 1.5));
}

/// Hangi pencere hangi bölüm, hangisi yanıyor.
class SceneLights extends ChangeNotifier {
  SceneLights(TickerProvider vsync) {
    _c = AnimationController(vsync: vsync, value: 1)..addListener(notifyListeners);
    _build([
      for (final n in const [8, 41, 21]) [for (var i = 0; i < n; i++) '?$n.$i'],
    ]);
  }

  late final AnimationController _c;
  List<List<String>> _ids = const [];
  List<WindowBlock> blocks = const []; // sol: Destek, orta: Dahili, sağ: Cerrahi
  Set<String> _lit = const {};
  Map<String, double> _from = const {};
  double _spread = 0;
  final _index = <String, (int, int)>{};

  void _build(List<List<String>> ids) {
    _ids = ids;
    const shapes = [0.45, 1.25, 0.42]; // kat / sütun oranı
    blocks = [
      for (var i = 0; i < 3; i++) _fit(ids[i], shapes[i]),
    ];
    const gap = 9.0;
    var x = -(blocks.fold<double>(0, (a, b) => a + b.w) + gap * 2) / 2;
    _index.clear();
    for (var b = 0; b < 3; b++) {
      blocks[b].x = x;
      x += blocks[b].w + gap;
      for (var i = 0; i < blocks[b].ids.length; i++) {
        _index[blocks[b].ids[i]] = (b, i);
      }
    }
  }

  static WindowBlock _fit(List<String> ids, double shape) {
    final n = ids.length;
    var best = WindowBlock(ids, 3, (n / 3).ceil());
    var score = double.infinity;
    for (var c = 2; c <= 9; c++) {
      final r = (n / c).ceil();
      final s = (c * r - n) * 1.2 + (r / c - shape).abs() * 7;
      if (s < score) {
        score = s;
        best = WindowBlock(ids, c, r);
      }
    }
    return best;
  }

  double get halfWidth => -blocks.first.x;

  Offset? centerOf(String id) {
    final at = _index[id];
    return at == null ? null : blocks[at.$1].center(at.$2);
  }

  /// O günün girilmiş bölümlerini yakar; değişen pencereler göz kırparak yanar.
  void show(List<Department> deps, Set<String> lit) {
    bool other(Department d) => d.category != 'Destek' && d.category != 'Cerrahi';
    final tree = [for (final n in buildTree(deps)) ...n.all];
    final ids = [
      [for (final d in tree) if (d.category == 'Destek') d.id],
      [for (final d in tree) if (other(d)) d.id],
      [for (final d in tree) if (d.category == 'Cerrahi') d.id],
    ];
    for (final (i, l) in ids.indexed) {
      if (l.isEmpty) l.add('?bos$i');
    }
    _apply(ids, lit);
  }

  /// Giriş ekranında henüz veri yokken hastane boş durmasın.
  void showSample() {
    if (_lit.isNotEmpty) return;
    var n = 0;
    relight({for (final l in _ids) for (final id in l) if (_noise(n++ * 3.7) < 0.62) id});
  }

  /// Bölümler aynı, yalnızca yananlar değişti.
  void relight(Set<String> lit) => _apply(_ids, lit);

  void _apply(List<List<String>> ids, Set<String> lit) {
    final same = listEquals(ids[0], _ids[0]) && listEquals(ids[1], _ids[1]) && listEquals(ids[2], _ids[2]);
    if (same && setEquals(lit, _lit)) return;
    final changed = lit.difference(_lit).length + _lit.difference(lit).length;
    _from = {for (final l in ids) for (final id in l) id: brightness(id)};
    if (!same) _build(ids);
    _lit = {...lit};
    _spread = changed > 3 ? 0.6 : 0;
    if (calmMotion) {
      _c.value = 1;
      notifyListeners();
    } else {
      _c.duration = Duration(milliseconds: changed > 3 ? 1100 : 750);
      _c.forward(from: 0);
    }
  }

  double brightness(String id) {
    final to = _lit.contains(id) ? 1.0 : 0.0;
    final from = _from[id] ?? 0;
    if (_c.value >= 1 || from == to) return to;
    final start = _spread * _noise(id.hashCode % 997);
    final t = ((_c.value - start) / (1 - _spread)).clamp(0.0, 1.0);
    if (to < from) return from + (to - from) * t;
    final blink = t > 0 && t < 0.5 && math.sin(t * 24) < -0.15 ? 0.3 : 1.0;
    return (from + (to - from) * math.min(1, t * 1.6)) * blink;
  }

  /// Açılış işaretinin ortası: Dahili blokunun ortasındaki 3x3 pencere.
  (int, int) get _markAt => (blocks[1].cols ~/ 2, blocks[1].rows ~/ 2);
  Offset get markCenter {
    final (c, r) = _markAt;
    return blocks[1].center(r * blocks[1].cols + c);
  }

  /// 0: işaretin dışında, 1: sönük köşe, 2: artının yanan penceresi.
  int markCell(int block, int i) {
    if (block != 1) return 0;
    final (c, r) = _markAt;
    final dc = (i % blocks[1].cols - c).abs(), dr = (i ~/ blocks[1].cols - r).abs();
    if (dc > 1 || dr > 1) return 0;
    return dc + dr < 2 ? 2 : 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }
}

// ============================================================ Gökyüzü

class _Sky {
  const _Sky(this.h, this.top, this.mid, this.low, this.wall, this.dim, this.night);
  final double h, night;
  final Color top, mid, low, wall, dim;

  static const _keys = [
    _Sky(0, Color(0xFF03202B), Color(0xFF07404B), Color(0xFF12636A), Color(0xFF04222B), Color(0xFF0E3A44), 1),
    _Sky(5, Color(0xFF052B39), Color(0xFF0D5160), Color(0xFF2F7F84), Color(0xFF052A34), Color(0xFF114450), 0.9),
    _Sky(6.6, Color(0xFF0B4659), Color(0xFF38757F), Color(0xFFEDB38E), Color(0xFF08343E), Color(0xFF1B5560), 0.45),
    _Sky(8, Color(0xFF0A5A69), Color(0xFF449995), Color(0xFFF8D9AC), Color(0xFF0B4650), Color(0xFF256872), 0),
    _Sky(12, Color(0xFF05646F), Color(0xFF2F9D98), Color(0xFFBDE9DF), Color(0xFF0A4C55), Color(0xFF28717A), 0),
    _Sky(15.5, Color(0xFF066069), Color(0xFF3C9C95), Color(0xFFDDEBD0), Color(0xFF0A4951), Color(0xFF276E76), 0),
    _Sky(17, Color(0xFF0D4A5E), Color(0xFF62828C), Color(0xFFF9BE8E), Color(0xFF0A3D48), Color(0xFF1F5C68), 0.15),
    _Sky(18.2, Color(0xFF113E58), Color(0xFF7C6085), Color(0xFFF0906F), Color(0xFF082F3B), Color(0xFF174C59), 0.55),
    _Sky(19.6, Color(0xFF092E42), Color(0xFF38506F), Color(0xFF9A6A88), Color(0xFF05262F), Color(0xFF0F3E48), 0.85),
    _Sky(21, Color(0xFF042634), Color(0xFF094654), Color(0xFF1A6A73), Color(0xFF04232C), Color(0xFF0E3B45), 1),
    _Sky(24, Color(0xFF03202B), Color(0xFF07404B), Color(0xFF12636A), Color(0xFF04222B), Color(0xFF0E3A44), 1),
  ];

  static _Sky at(double hour) {
    final h = hour % 24;
    var i = 0;
    while (h > _keys[i + 1].h) {
      i++;
    }
    final a = _keys[i], b = _keys[i + 1], t = (h - a.h) / (b.h - a.h);
    Color c(Color p, Color q) => Color.lerp(p, q, t)!;
    return _Sky(h, c(a.top, b.top), c(a.mid, b.mid), c(a.low, b.low), c(a.wall, b.wall), c(a.dim, b.dim),
        a.night + (b.night - a.night) * t);
  }
}

/// Başlık çubuğunun zemini (sahnenin zeminiyle aynı).
Color _groundColor(Color wall) => Color.lerp(wall, Colors.black, 0.25)!;

class ScenePainter extends CustomPainter {
  ScenePainter({
    required this.lights,
    required this.view,
    required this.band,
    required this.safeTop,
    this.page,
    this.curve = 0,
    this.collapse = 0,
    this.dimmed = false,
    this.focusId,
    this.ride,
    this.twinkle,
  }) : super(repaint: Listenable.merge([lights, ?ride, ?twinkle]));

  final SceneLights lights;
  final SceneView view;

  /// Yer çizgisinin altında kalan (arama çubuğunun durduğu) kısım.
  final double band;
  final double safeTop;

  /// Altta sayfa zeminiyle birleşen yuvarlak köşeler.
  final Color? page;
  final double curve;
  final double collapse;
  final bool dimmed;
  final String? focusId;

  /// Ambulansın yolu (0..1).
  final Animation<double>? ride;
  final Animation<double>? twinkle;

  static final _p = Paint()..isAntiAlias = true;
  static Paint _fill(Color c) => _p
    ..shader = null
    ..color = c;
  static Paint _shade(ui.Shader g) => _p
    ..color = const Color(0xFFFFFFFF)
    ..shader = g;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, ground = h - band, z = view.zoom;
    final s = _Sky.at(view.hour);
    final m = view.mark, show = 1 - m, night = s.night;
    final wall = Color.lerp(s.wall, petrolDeep, m)!;
    final roof = Color.lerp(wall, Colors.white, 0.13)!;
    final full = view.sky + safeTop;
    double sx(double x) => (x - view.x) * z + w / 2;
    double sy(double y) => ground + (y - view.y) * z;
    // Kamera yukarıdaysa yer çizgisi başlık çubuğundan önce başlar (açılıştaki geniş plan).
    final soil = math.min(ground, sy(0));
    void rrect(Rect r, double rad, Color c) =>
        canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(rad)), _fill(c));
    void dot(double x, double y, double r, Color c) => canvas.drawCircle(Offset(x, y), r, _fill(c));
    void glow(double x, double y, double r, Color c, double a) {
      if (a <= 0.01) return;
      canvas.drawCircle(Offset(x, y), r,
          _shade(ui.Gradient.radial(Offset(x, y), r, [c.withValues(alpha: a), c.withValues(alpha: 0)])));
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // Gökyüzü
    if (m < 1) {
      canvas.drawRect(
          Rect.fromLTWH(0, 0, w, h),
          _shade(ui.Gradient.linear(Offset(0, soil - full), Offset(0, soil), [s.top, s.top, s.mid, s.low],
              const [0, 0.34, 0.76, 1])));
    }
    if (m > 0) canvas.drawRect(Offset.zero & size, _fill(petrolDeep.withValues(alpha: m)));

    final airy = show * (1 - view.focus);
    if (airy > 0.01) {
      // Yıldızlar
      if (night > 0.05) {
        final n = (w / 9).clamp(40, 110).toInt();
        for (var i = 0; i < n; i++) {
          dot(_noise(i) * w, soil - full + _noise(i + 90) * full * 0.74, 0.5 + _noise(i + 40) * 0.95,
              Colors.white.withValues(alpha: (0.25 + _noise(i + 7) * 0.6) * night * airy));
        }
      }
      // Nöbet yayı: güneş ya da ay nöbetin neresinde
      final arc = view.arc * airy;
      if (arc > 0.01) {
        final done = ((view.hour - 8) % 24) / 24;
        const pad = 26.0;
        final base = soil - 6, peak = soil - view.sky * 0.52;
        Offset at(double t) => Offset(pad + (w - pad * 2) * t, base - (base - peak) * math.sin(math.pi * t));
        final steps = (w / 8.5).clamp(40, 90).toInt();
        for (var i = 0; i <= steps; i++) {
          final o = at(i / steps);
          if (o.dy > soil - 14) continue;
          final past = i / steps <= done;
          dot(o.dx, o.dy, past ? 1.2 : 0.95, Colors.white.withValues(alpha: (past ? 0.66 : 0.28) * arc));
        }
        final o = at(done.clamp(0.045, 0.955));
        final body = Color.lerp(const Color(0xFFF3F7EE), const Color(0xFFFFD978), ((1 - night) * 1.4).clamp(0, 1))!;
        glow(o.dx, o.dy, 56, body, 0.42 * arc);
        dot(o.dx, o.dy, 11.5, body.withValues(alpha: arc));
        if (night > 0.5) {
          final c = const Color(0xFF14505A).withValues(alpha: 0.16 * night * arc);
          dot(o.dx - 3.5, o.dy - 2.5, 2.7, c);
          dot(o.dx + 3.2, o.dy + 1.6, 3.4, c);
          dot(o.dx - 1.6, o.dy + 5, 1.7, c);
        }
      }
      // Bulutlar
      if (night < 0.9) {
        void cloud(double cx, double cy, double k, double a) {
          final path = Path()
            ..addRRect(RRect.fromRectAndRadius(
                Rect.fromLTWH(cx - 27 * k, cy, 54 * k, 9 * k), Radius.circular(4.5 * k)));
          for (final (dx, dy, r) in const [(-18.0, 0.0, 9.0), (-6.0, -6.0, 12.0), (9.0, -2.0, 10.0), (20.0, 1.0, 7.0)]) {
            path.addOval(Rect.fromCircle(center: Offset(cx + dx * k, cy + dy * k), radius: r * k));
          }
          canvas.drawPath(path, _fill(Colors.white.withValues(alpha: a * (1 - night) * airy)));
        }

        cloud(w * 0.15 - view.x * 0.06, soil - view.sky * 0.42, 0.9, 0.26);
        cloud(w * 0.88 - view.x * 0.06, soil - view.sky * 0.52, 0.72, 0.2);
      }
      // Tepeler
      void hill(List<(double, double)> pts, Color c) {
        final path = Path()
          ..moveTo(-20, h)
          ..lineTo(-20, soil - pts.first.$2);
        var px = -20.0, py = soil - pts.first.$2;
        for (final (fx, up) in pts.skip(1)) {
          final x = fx * w, y = soil - up, mid = (px + x) / 2;
          path.cubicTo(mid, py, mid, y, x, y);
          px = x;
          py = y;
        }
        path
          ..lineTo(w + 20, h)
          ..close();
        canvas.drawPath(path, _fill(c));
      }

      final k = 0.55 + z.clamp(0.4, 1.3) * 0.45, drift = -view.x * 0.25 / w;
      hill([(0, 26 * k), (0.22 + drift, 44 * k), (0.46 + drift, 22 * k), (0.78 + drift, 50 * k), (1.2, 24 * k)],
          Color.lerp(s.low, s.mid, 0.55)!.withValues(alpha: 0.9 * airy));
      hill([(0, 16 * k), (0.3 + drift * 1.6, 14 * k), (0.62 + drift * 1.6, 26 * k), (1.25, 12 * k)],
          Color.lerp(s.mid, s.wall, 0.45)!.withValues(alpha: airy));
      // Ağaçlar
      final half = lights.halfWidth, leaf = Color.lerp(wall, s.mid, 0.28)!.withValues(alpha: airy);
      for (final (dx, k) in const [
        (-14.0, 1.05), (-34.0, 0.8), (-62.0, 1.1), (-95.0, 0.8), (-128.0, 1.0), //
        (16.0, 1.1), (37.0, 0.85), (60.0, 1.0), (96.0, 0.9), (131.0, 1.15), (150.0, 0.8),
      ]) {
        final x = sx(dx < 0 ? -half + dx : half + dx), y = sy(0);
        if (x < -20 || x > w + 20) continue;
        canvas.drawRect(Rect.fromLTWH(x - z, y - 12 * k * z, 2 * z, 12 * k * z), _fill(leaf));
        canvas.drawOval(Rect.fromCenter(center: Offset(x, y - 19 * k * z), width: 16 * k * z, height: 22 * k * z),
            _fill(leaf));
      }
    }

    // Bölüm sayfasında duvar bütün başlığı kaplar
    if (view.focus > 0) {
      canvas.drawRect(Rect.fromLTRB(0, 0, w, h), _fill(wall.withValues(alpha: view.focus.clamp(0, 1) * show)));
    }
    // Bloklar
    final amber = lamp, blockAlpha = show * (1 - view.focus);
    final side = Color.lerp(wall, Colors.white, 0.07)!;
    final dim = Color.lerp(s.dim, markDim, m)!;
    for (var b = 0; b < lights.blocks.length; b++) {
      final block = lights.blocks[b];
      final r = Rect.fromLTRB(sx(block.x), sy(-block.h), sx(block.x + block.w), sy(6));
      if (r.right < -40 || r.left > w + 40) continue;
      if (blockAlpha > 0.01) {
        canvas.drawRRect(
            RRect.fromRectAndCorners(r, topLeft: Radius.circular(5 * z), topRight: Radius.circular(5 * z)),
            _fill(wall.withValues(alpha: math.min(1, blockAlpha * 2))));
        canvas.drawRRect(
            RRect.fromRectAndCorners(Rect.fromLTRB(r.right - 5 * z, r.top, r.right, r.bottom),
                topRight: Radius.circular(5 * z)),
            _fill(side.withValues(alpha: blockAlpha)));
        if (b != 1) {
          rrect(Rect.fromLTWH(r.left + r.width * 0.62, r.top - 9 * z, 15 * z, 9 * z), 2 * z,
              roof.withValues(alpha: blockAlpha));
        }
        rrect(Rect.fromLTRB(r.left - 2 * z, r.top - 2.6 * z, r.right + 2 * z, r.top + 2.4 * z), 2.5 * z,
            roof.withValues(alpha: blockAlpha));
      }
      for (var i = 0; i < block.ids.length; i++) {
        final c = block.center(i), id = block.ids[i];
        final win = Rect.fromCenter(center: Offset(sx(c.dx), sy(c.dy)), width: _winW * z, height: _winH * z);
        if (win.right < -20 || win.left > w + 20 || win.bottom < -20 || win.top > h) continue;
        final cell = m > 0 ? lights.markCell(b, i) : 0;
        var a = lights.brightness(id);
        if (view.wait > 0 && twinkle != null) {
          final k = b * 57 + i;
          if (_noise(k + 77) < 0.34) {
            final x = (twinkle!.value + _noise(k)) % 1;
            a = math.max(a, x < 0.6 ? math.sin(math.pi * x / 0.6) * view.wait : 0);
          }
        }
        if (cell == 2) a = math.max(a, m);
        if (cell == 1) a *= show;
        final far = focusId == null || focusId == id ? 1.0 : 1 - 0.84 * view.focus;
        final vis = (cell > 0 ? 1.0 : show) * far;
        if (vis < 0.01) continue;
        if (a > 0.01 && focusId == id && view.focus > 0.5) {
          glow(win.center.dx, win.center.dy, win.height * 1.7, amber, 0.5 * a * view.focus);
        } else if (a > 0.01) {
          final g = a * vis * show * (0.4 + 0.6 * night);
          rrect(win.inflate(5.5 * z), 7 * z, amber.withValues(alpha: 0.09 * g));
          rrect(win.inflate(2.6 * z), 4.6 * z, amber.withValues(alpha: 0.18 * g));
        }
        rrect(win, 2.6 * z, Color.lerp(dim, amber, a)!.withValues(alpha: vis));
        if (a > 0.01) {
          rrect(Rect.fromLTRB(win.left + 1.4 * z, win.center.dy, win.right - 1.4 * z, win.bottom - 1.4 * z), 1.6 * z,
              lampHot.withValues(alpha: 0.85 * a * vis));
        }
        if (z > 0.8 && show > 0.01) {
          canvas.drawRect(Rect.fromCenter(center: win.center, width: 0.9 * z, height: win.height),
              _fill(wall.withValues(alpha: 0.75 * vis * show)));
        }
      }
    }

    if (airy > 0.01) {
      // Çatıdaki artı
      final tower = lights.blocks[1];
      final cx = sx(tower.x + tower.w / 2), top = sy(-tower.h), cy = top - 15.5 * z;
      canvas.drawRect(Rect.fromLTWH(cx - 6 * z, top - 6 * z, 1.8 * z, 6 * z), _fill(roof.withValues(alpha: airy)));
      canvas.drawRect(Rect.fromLTWH(cx + 4.2 * z, top - 6 * z, 1.8 * z, 6 * z), _fill(roof.withValues(alpha: airy)));
      glow(cx, cy, 30 * z, const Color(0xFF5EEAD4), 0.5 * (0.3 + 0.7 * night) * airy);
      final white = Colors.white.withValues(alpha: airy);
      rrect(Rect.fromCenter(center: Offset(cx, cy), width: 6.4 * z, height: 20 * z), 2.2 * z, white);
      rrect(Rect.fromCenter(center: Offset(cx, cy), width: 20 * z, height: 6.4 * z), 2.2 * z, white);
      // Sokak lambaları
      for (final dx in [-lights.halfWidth - 24, lights.halfWidth + 26, lights.halfWidth + 112]) {
        final x = sx(dx), y = sy(0);
        if (x < -30 || x > w + 30) continue;
        canvas.drawRect(Rect.fromLTWH(x - 0.7 * z, y - 31 * z, 1.4 * z, 31 * z), _fill(roof.withValues(alpha: airy)));
        glow(x, y - 32 * z, 20 * z, amber, 0.5 * night * airy);
        dot(x, y - 32 * z, 2.4 * z, Color.lerp(roof, lampHot, 0.2 + 0.8 * night)!.withValues(alpha: airy));
      }
      if (ride != null && ride!.value > 0 && ride!.value < 1) _ambulance(canvas, -50 + (w + 100) * ride!.value, sy(0) + 1.5 * z, math.max(0.75, z * 0.95), night, ride!.value);
    }

    // Yer
    final floor = _groundColor(wall);
    if (show > 0.01) {
      canvas.drawRect(Rect.fromLTRB(0, soil, w, h), _fill(floor.withValues(alpha: math.min(1, show * 1.6))));
      canvas.drawRect(Rect.fromLTWH(0, soil, w, 1.4),
          _fill(Color.lerp(s.wall, s.low, 0.2)!.withValues(alpha: airy)));
    }
    if (dimmed && show > 0.01) {
      canvas.drawRect(Rect.fromLTRB(0, 0, w, ground), _fill(const Color(0xFF041318).withValues(alpha: 0.3 * show * (1 - night))));
    }
    if (collapse > 0) {
      canvas.drawRect(Rect.fromLTRB(0, 0, w, ground + 2), _fill(floor.withValues(alpha: Curves.easeIn.transform(collapse))));
    }
    if (page != null) {
      canvas.drawRRect(
          RRect.fromRectAndCorners(Rect.fromLTRB(0, h - curve, w, h + 2),
              topLeft: Radius.circular(curve + 2), topRight: Radius.circular(curve + 2)),
          _fill(page!));
    }
    canvas.restore();
  }

  void _ambulance(Canvas canvas, double x, double y, double q, double night, double t) {
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(q);
    if (night > 0.1) {
      canvas.drawPath(
          Path()
            ..moveTo(17, -6)
            ..lineTo(60, -11)
            ..lineTo(60, 0)
            ..lineTo(17, -3)
            ..close(),
          _shade(ui.Gradient.linear(const Offset(17, 0), const Offset(60, 0),
              [const Color(0xFFFFF0BE).withValues(alpha: 0.5 * night), const Color(0x00FFF0BE)])));
    }
    const body = Color(0xFFF7FBFA), red = Color(0xFFE2483D);
    canvas.drawRRect(RRect.fromLTRBR(-18, -17, 6, -3, const Radius.circular(2.4)), _fill(body));
    canvas.drawPath(
        Path()
          ..moveTo(5, -14)
          ..lineTo(11, -14)
          ..quadraticBezierTo(13, -14, 14, -11)
          ..lineTo(17, -9)
          ..lineTo(17, -3)
          ..lineTo(5, -3)
          ..close(),
        _fill(body));
    canvas.drawPath(
        Path()
          ..moveTo(7.4, -12.4)
          ..lineTo(11, -12.4)
          ..lineTo(13, -8.6)
          ..lineTo(7.4, -8.6)
          ..close(),
        _fill(const Color(0xFF0B3F48)));
    canvas.drawRect(const Rect.fromLTWH(-18, -7.6, 23, 2), _fill(red));
    canvas.drawRect(const Rect.fromLTWH(-8, -14.6, 1.8, 5.6), _fill(red));
    canvas.drawRect(const Rect.fromLTWH(-9.9, -12.7, 5.6, 1.8), _fill(red));
    for (final dx in const [-11.0, 10.0]) {
      canvas.drawCircle(Offset(dx, -2.4), 3.4, _fill(const Color(0xFF062A33)));
      canvas.drawCircle(Offset(dx, -2.4), 1.4, _fill(const Color(0xFF9DB8B6)));
    }
    canvas.drawRRect(RRect.fromLTRBR(-1, -19.4, 4, -16.8, const Radius.circular(1.2)),
        _fill(math.sin(t * 46) > 0 ? const Color(0xFFFF5A4E) : const Color(0xFF5AB7FF)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(ScenePainter o) =>
      o.view != view ||
      o.band != band ||
      o.page != page ||
      o.collapse != collapse ||
      o.dimmed != dimmed ||
      o.focusId != focusId;
}

// ============================================================ İşaret (logo)

/// Konsül işareti: artı biçiminde yanan beş pencere.
class KonsulMark extends StatelessWidget {
  const KonsulMark({super.key, this.size = 48, this.tile = petrolDeep});
  final double size;
  final Color? tile;

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: CustomPaint(size: Size.square(size), painter: _MarkPainter(tile)));
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.tile);
  final Color? tile;

  @override
  void paint(Canvas canvas, Size size) {
    if (tile != null) {
      canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * 0.27)),
          Paint()..color = tile!);
    }
    final z = size.height * (tile == null ? 1 : 0.64) / (_cellH * 2 + _winH);
    for (var c = -1; c <= 1; c++) {
      for (var r = -1; r <= 1; r++) {
        final on = c.abs() + r.abs() < 2;
        final win = Rect.fromCenter(
            center: size.center(Offset(c * _cellW * z, r * _cellH * z)), width: _winW * z, height: _winH * z);
        canvas.drawRRect(RRect.fromRectAndRadius(win, Radius.circular(2.6 * z)),
            Paint()..color = on ? lamp : markDim);
        if (on) {
          canvas.drawRRect(
              RRect.fromLTRBR(win.left + 1.4 * z, win.center.dy, win.right - 1.4 * z, win.bottom - 1.4 * z,
                  Radius.circular(1.6 * z)),
              Paint()..color = lampHot.withValues(alpha: 0.85));
        }
      }
    }
  }

  @override
  bool shouldRepaint(_MarkPainter o) => o.tile != tile;
}

// ============================================================ Başlık

/// Sekme görünür mü ve hangi yönden geldi; görünmeyen sekmenin başlığı kamerayı izlemez.
class TabVisible extends InheritedWidget {
  const TabVisible({super.key, required this.visible, this.direction = 1, required super.child});
  final bool visible;
  final int direction;

  static bool of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<TabVisible>()?.visible ?? true;
  static int directionOf(BuildContext c) => c.getInheritedWidgetOfExactType<TabVisible>()?.direction ?? 1;

  @override
  bool updateShouldNotify(TabVisible old) => old.visible != visible;
}

/// Sahneli başlık. Kaydırınca gökyüzü yukarı çıkar, geriye yer çizgisi (arama çubuğu) kalır.
class SceneHeader extends StatelessWidget {
  const SceneHeader({super.key, required this.top, this.bar, this.barHeight = 52, this.focusId, this.ride});
  final Widget top;
  final Widget? bar;
  final double barHeight;
  final String? focusId;
  final Animation<double>? ride;

  static const curve = 22.0;
  static double bandOf({bool bar = true, double barHeight = 52}) => bar ? 10 + barHeight + 12 + curve : 8 + curve;

  @override
  Widget build(BuildContext context) {
    final scene = SceneScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final safe = MediaQuery.paddingOf(context).top;
    final band = bandOf(bar: bar != null, barHeight: barHeight);
    return AnimatedBuilder(
      animation: TabVisible.of(context) ? scene.camera : const AlwaysStoppedAnimation<double>(0),
      builder: (context, _) => SliverPersistentHeader(
        pinned: true,
        delegate: _HeaderDelegate(
          view: scene.camera.view,
          lights: scene.lights,
          safe: safe,
          band: band,
          page: cs.surface,
          dimmed: !cs.isLight,
          top: top,
          bar: bar,
          barHeight: barHeight,
          focusId: focusId,
          ride: ride,
        ),
      ),
    );
  }
}

class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  _HeaderDelegate({
    required this.view,
    required this.lights,
    required this.safe,
    required this.band,
    required this.page,
    required this.dimmed,
    required this.top,
    required this.bar,
    required this.barHeight,
    required this.focusId,
    required this.ride,
  });
  final SceneView view;
  final SceneLights lights;
  final double safe, band, barHeight;
  final Color page;
  final bool dimmed;
  final Widget top;
  final Widget? bar;
  final String? focusId;
  final Animation<double>? ride;

  @override
  double get maxExtent => safe + view.sky + band;
  @override
  double get minExtent => safe + band;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final p = view.sky <= 0 ? 1.0 : (shrinkOffset / view.sky).clamp(0.0, 1.0);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent),
      child: Stack(fit: StackFit.expand, clipBehavior: Clip.hardEdge, children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: ScenePainter(
              lights: lights,
              view: view,
              band: band,
              safeTop: safe,
              page: page,
              curve: SceneHeader.curve,
              collapse: p,
              dimmed: dimmed,
              focusId: focusId,
              ride: ride,
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: safe - shrinkOffset * 0.8,
          height: math.max(0, view.sky),
          child: IgnorePointer(
            ignoring: p > 0.6,
            child: Opacity(
              opacity: (1 - p * 1.7).clamp(0.0, 1.0),
              child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: HeaderWidth(child: top)),
            ),
          ),
        ),
        if (bar != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: SceneHeader.curve + 12,
            height: barHeight,
            child: HeaderWidth(child: bar!),
          ),
      ]),
    );
  }

  @override
  bool shouldRebuild(_HeaderDelegate old) => true;
}

/// Geniş ekranda içeriğin ortalandığı genişlik.
class HeaderWidth extends StatelessWidget {
  const HeaderWidth({super.key, required this.child, this.max = 860});
  final Widget child;
  final double max;
  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: max),
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(width: double.infinity, child: child)),
        ),
      );
}

// ============================================================ Sahne sahibi ve açılış

/// Açılış örtüsünün ineceği başlık: hangi görünüm, ne kadar yükseklik (durum çubuğu hariç).
typedef SceneLanding = ({SceneView view, double height, double band});

class SceneScope extends InheritedWidget {
  const SceneScope({super.key, required this.lights, required this.camera, required this.landing, required super.child});
  final SceneLights lights;
  final SceneCamera camera;
  final ValueNotifier<SceneLanding?> landing;

  static SceneScope of(BuildContext c) => c.getInheritedWidgetOfExactType<SceneScope>()!;

  @override
  bool updateShouldNotify(SceneScope old) => false;
}

/// Sahneli bir sayfa ilk belirdiğinde kamerayı yerleştirir. Açılış sürüyorsa örtü bu başlığa iner,
/// değilse kamera bir önceki sayfanın bakışından buraya kayar.
void settleScene(BuildContext context, SceneView v, {bool bar = true, double left = 0, bool glide = true}) {
  final scene = SceneScope.of(context);
  final opening = scene.landing.value == null;
  final band = SceneHeader.bandOf(bar: bar);
  scene.camera.home = v;
  if (opening) scene.camera.prime(v);
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!opening) glide ? scene.camera.go(v) : scene.camera.jump(v);
    scene.landing.value = (view: v.copyWith(x: v.x - left / 2 / v.zoom), height: v.sky + band, band: band);
  });
}

/// Sahneli sayfanın bakışını ekran boyutu belli olunca kurar; ekran dönerse yeniden yerleştirir.
mixin SceneSettler<T extends StatefulWidget> on State<T> {
  Size? _settledFor;

  SceneView sceneView(Size size);
  bool get sceneBar => true;

  /// Bakış ilk kez kurulunca bir kez çağrılır.
  void sceneSettled() {}

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    // Android ilk karede boyutu sıfır bildirebilir.
    if (size.isEmpty || size == _settledFor) return;
    final first = _settledFor == null;
    _settledFor = size;
    settleScene(context, sceneView(size), bar: sceneBar, glide: first);
    if (first) sceneSettled();
  }
}

/// MaterialApp'in içini sarar: sahneyi yaşatır ve açılışı oynatır.
class SceneHost extends StatefulWidget {
  const SceneHost({super.key, required this.child, this.opening = true});
  final Widget child;
  final bool opening;

  @override
  State<SceneHost> createState() => _SceneHostState();
}

class _SceneHostState extends State<SceneHost> with TickerProviderStateMixin {
  late final _lights = SceneLights(this);
  late final _camera = SceneCamera(this);
  final _landing = ValueNotifier<SceneLanding?>(null);
  late bool _opening = widget.opening;

  @override
  void dispose() {
    _lights.dispose();
    _camera.dispose();
    _landing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SceneScope(
        lights: _lights,
        camera: _camera,
        landing: _landing,
        child: Stack(textDirection: TextDirection.ltr, fit: StackFit.expand, children: [
          widget.child,
          if (_opening)
            Positioned.fill(
              child: _Opening(lights: _lights, landing: _landing, onDone: () => setState(() => _opening = false)),
            ),
        ]),
      );
}

/// Uygulama simgesindeki artı, hastanenin yanan pencerelerine dönüşür ve sayfanın başlığına iner.
/// Veri hazırsa toplam bir saniyeden kısa sürer; değilse pencereler yanıp sönerek bekler.
class _Opening extends StatefulWidget {
  const _Opening({required this.lights, required this.landing, required this.onDone});
  final SceneLights lights;
  final ValueNotifier<SceneLanding?> landing;
  final VoidCallback onDone;

  /// İşaretin açılıştaki büyüklüğü; Android ve web açılış resimleriyle aynı.
  static const markZoom = 2.2;

  @override
  State<_Opening> createState() => _OpeningState();
}

class _OpeningState extends State<_Opening> with TickerProviderStateMixin {
  late final _cam = SceneCamera(this);
  late final _twinkle = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 180), value: 1);
  Timer? _slow;
  bool _late = false, _started = false, _leaving = false;
  double _band = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    if (_started || size.isEmpty) return;
    _started = true;
    final hour = sceneHour(currentShiftDate());
    final at = widget.lights.markCenter;
    // Yer ekranın altında, işaret tam ortada.
    _cam.prime(SceneView(
      x: at.dx,
      y: at.dy + size.height / 2 / _Opening.markZoom,
      zoom: _Opening.markZoom,
      sky: size.height,
      hour: hour,
      mark: 1,
      extent: size.height,
    ));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.landing.addListener(_land);
      _land();
      if (_leaving) return;
      _twinkle.repeat();
      _slow = Timer(const Duration(seconds: 4), () => mounted ? setState(() => _late = true) : null);
      _cam.go(
        SceneView(
          zoom: (size.width / 412).clamp(0.8, 1.5),
          y: size.height * 0.3 / (size.width / 412).clamp(0.8, 1.5),
          sky: size.height,
          hour: hour,
          wait: 1,
          extent: size.height,
        ),
        duration: const Duration(milliseconds: 820),
      );
    });
  }

  Future<void> _land() async {
    final l = widget.landing.value;
    if (l == null || _leaving) return;
    _leaving = true;
    _slow?.cancel();
    if (_late) setState(() => _late = false);
    _band = l.band;
    final ms = _cam.view.mark > 0.5 ? 800 : 600;
    _cam.go(l.view.copyWith(extent: l.height), duration: Duration(milliseconds: ms));
    if (!calmMotion) {
      // Kamera yerine otururken başlık yazıları belirmeye başlar.
      await Future<void>.delayed(Duration(milliseconds: (ms * 0.72).round()));
      if (!mounted) return;
      await _fade.reverse().orCancel.catchError((_) {});
    }
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    widget.landing.removeListener(_land);
    _slow?.cancel();
    _cam.dispose();
    _twinkle.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context).top;
    return AbsorbPointer(
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: _fade,
          child: AnimatedBuilder(
            animation: _cam,
            builder: (context, _) {
              final v = _cam.view;
              // İnerken alt kenar yükselir; yer çizgisi başlıktaki yerine oturur.
              final t = _leaving && _band > 0
                  ? ((size.height - v.extent) / math.max(1, size.height - _cam._b.extent)).clamp(0.0, 1.0)
                  : 0.0;
              return Stack(children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: v.extent + safe * t,
                  child: CustomPaint(
                    painter: ScenePainter(
                      lights: widget.lights,
                      view: v,
                      band: _band * t,
                      safeTop: safe,
                      page: t > 0 ? cs.surface : null,
                      curve: SceneHeader.curve * t,
                      dimmed: !cs.isLight,
                      twinkle: _twinkle,
                    ),
                  ),
                ),
                if (_late)
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: 56,
                    child: Text('Sunucuya bağlanılıyor…',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9), fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}
