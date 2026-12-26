import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Dolu halka (yüzde). Ortada değer, altında etiket.
class RingStat extends StatelessWidget {
  const RingStat({super.key, required this.value, required this.color, required this.label, required this.caption});
  final double value; // 0..1
  final Color color;
  final String label;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
      SizedBox(
        width: 88,
        height: 88,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0, 1)),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => CustomPaint(
            painter: _RingPainter(v, color, cs.surfaceContainerHighest),
            child: Center(
              child: Text('%${(v * 100).round()}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ),
      Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      Text(caption, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5, fontWeight: FontWeight.w600)),
    ]);
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.color, this.track);
  final double v;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 10.0;
    final r = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    if (v <= 0) return;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, p);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.color != color || o.track != track;
}

/// Tek seriden oluşan, dokunulunca değeri gösteren sütun grafik.
class BarChart extends StatefulWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.tooltip,
    required this.color,
    this.highlight,
    this.height = 190,
  });
  final List<int> values;
  final List<String> labels; // eksen altı (kısa)
  final String Function(int index) tooltip; // seçilince gösterilecek metin
  final Color color;
  final int? highlight; // vurgulanan sütun (ör. bugün)
  final double height;

  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> {
  int? _sel;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sel = _sel ?? widget.highlight;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        layoutBuilder: (child, old) => Stack(alignment: Alignment.centerLeft, children: [...old, ?child]),
        child: Text(
          sel == null ? 'Bir sütuna dokunun' : widget.tooltip(sel),
          key: ValueKey(sel),
          style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurface),
        ),
      ),
      LayoutBuilder(builder: (context, c) {
        final n = widget.values.length;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) {
            if (n == 0) return;
            final i = (d.localPosition.dx / (c.maxWidth / n)).floor().clamp(0, n - 1);
            setState(() => _sel = i);
          },
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (_, t, _) => SizedBox(
              height: widget.height,
              width: c.maxWidth,
              child: CustomPaint(
                painter: _BarPainter(
                  values: widget.values,
                  labels: widget.labels,
                  t: t,
                  color: widget.color,
                  muted: widget.color.withValues(alpha: 0.38),
                  grid: cs.outlineVariant.withValues(alpha: 0.45),
                  ink: cs.onSurfaceVariant,
                  selected: sel,
                ),
              ),
            ),
          ),
        );
      }),
    ]);
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.values,
    required this.labels,
    required this.t,
    required this.color,
    required this.muted,
    required this.grid,
    required this.ink,
    required this.selected,
  });
  final List<int> values;
  final List<String> labels;
  final double t;
  final Color color, muted, grid, ink;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const labelH = 20.0, leftW = 26.0;
    final plotH = size.height - labelH;
    final plotW = size.width - leftW;
    final maxV = math.max(1, values.reduce(math.max));
    final step = _niceStep(maxV);
    final top = (maxV / step).ceil() * step;

    final gridP = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var g = 0; g <= top; g += step) {
      final y = plotH - plotH * g / top;
      canvas.drawLine(Offset(leftW, y), Offset(size.width, y), gridP);
      _text(canvas, '$g', Offset(0, y - 7), 11, ink, width: leftW - 6, align: TextAlign.right);
    }

    final n = values.length;
    final slot = plotW / n;
    final barW = math.min(26.0, slot * 0.62);
    for (var i = 0; i < n; i++) {
      final h = plotH * values[i] / top * t;
      final x = leftW + slot * i + (slot - barW) / 2;
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(x, plotH - h, barW, h),
        topLeft: Radius.circular(barW * 0.32),
        topRight: Radius.circular(barW * 0.32),
      );
      canvas.drawRRect(rect, Paint()..color = (selected == i) ? color : muted);
      final showLabel = n <= 10 || i % 2 == (n - 1) % 2 || selected == i;
      if (showLabel) {
        _text(canvas, labels[i], Offset(leftW + slot * i, plotH + 5), 11, ink,
            width: slot, align: TextAlign.center, bold: selected == i);
      }
    }
  }

  int _niceStep(int maxV) {
    for (final s in [1, 2, 5, 10, 20, 25, 50, 100]) {
      if (maxV / s <= 4) return s;
    }
    return 200;
  }

  void _text(Canvas c, String s, Offset o, double size, Color color,
      {double width = 40, TextAlign align = TextAlign.left, bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(
          text: s, style: TextStyle(fontFamily: 'KonsulText', fontSize: size, color: color, fontWeight: bold ? FontWeight.w700 : FontWeight.w500)),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout(minWidth: width, maxWidth: width);
    tp.paint(c, o);
  }

  @override
  bool shouldRepaint(_BarPainter o) => o.t != t || o.selected != selected || o.values != values || o.color != color;
}

/// Yatay oran çubuğu satırı (sıralama listeleri için).
class MeterRow extends StatelessWidget {
  const MeterRow({
    super.key,
    required this.leading,
    required this.label,
    required this.value,
    required this.max,
    required this.color,
    this.valueLabel,
  });
  final Widget leading;
  final String label;
  final int value;
  final int max;
  final Color color;
  final String? valueLabel;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final f = max == 0 ? 0.0 : value / max;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(spacing: 12, children: [
        leading,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
            Row(children: [
              Expanded(
                child: Text(label,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              Text(valueLabel ?? '$value', style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Stack(children: [
                Container(height: 8, color: cs.surfaceContainerHighest),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: f),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => FractionallySizedBox(
                    widthFactor: v,
                    child: Container(height: 8, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6))),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}
