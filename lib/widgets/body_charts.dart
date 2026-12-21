import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// Weight over time: dots joined by a line, with a dashed goal line.
/// [points] are (day, kg) oldest first; [goal] gives the goal weight for a day.
class WeightChart extends StatelessWidget {
  const WeightChart({super.key, required this.points, required this.from, required this.to, this.goal, this.target, this.height = 200});
  final List<(int, double)> points;
  final int from, to;
  final double? Function(int day)? goal;
  final double? target;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _WeightPainter(points, from, to, goal, target)),
      );
}

class _WeightPainter extends CustomPainter {
  _WeightPainter(this.pts, this.from, this.to, this.goal, this.target);
  final List<(int, double)> pts;
  final int from, to;
  final double? Function(int)? goal;
  final double? target;

  static const _left = 34.0, _bottom = 20.0, _top = 8.0;

  void _text(Canvas c, String s, Offset at, {TextAlign align = TextAlign.left, Color color = AppColors.faint}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: ui(10, color: color)),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = align == TextAlign.right ? at.dx - tp.width : (align == TextAlign.center ? at.dx - tp.width / 2 : at.dx);
    tp.paint(c, Offset(dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (pts.isEmpty) return;
    final g0 = goal?.call(from), g1 = goal?.call(to);
    final ys = [for (final p in pts) p.$2, if (g0 != null) g0, if (g1 != null) g1, if (target != null) target!];
    var lo = ys.reduce(math.min), hi = ys.reduce(math.max);
    if (hi - lo < 2) {
      final mid = (hi + lo) / 2;
      lo = mid - 1;
      hi = mid + 1;
    }
    final pad = (hi - lo) * 0.12;
    lo -= pad;
    hi += pad;
    final w = size.width - _left, h = size.height - _bottom - _top;
    final span = math.max(1, to - from);
    double x(int d) => _left + (d - from) / span * w;
    double y(double kg) => _top + (hi - kg) / (hi - lo) * h;

    // Grid: 3 horizontal lines with labels.
    final grid = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final kg = lo + (hi - lo) * (0.15 + 0.35 * i);
      canvas.drawLine(Offset(_left, y(kg)), Offset(size.width, y(kg)), grid);
      _text(canvas, kg.toStringAsFixed(1), Offset(_left - 6, y(kg)), align: TextAlign.right);
    }
    String lbl(int d) {
      final t = dayDate(d);
      return '${t.day} ${monthShort[t.month - 1]}';
    }

    _text(canvas, lbl(from), Offset(_left, size.height - 7));
    _text(canvas, lbl(to), Offset(size.width, size.height - 7), align: TextAlign.right);

    // Target line.
    if (target != null) {
      final ty = y(target!);
      _dash(canvas, Offset(_left, ty), Offset(size.width, ty), AppColors.olive.withValues(alpha: .5));
      _text(canvas, 'target', Offset(size.width - 2, ty - 8), align: TextAlign.right, color: AppColors.olive);
    }
    // Goal pace line.
    if (g0 != null && g1 != null) {
      _dash(canvas, Offset(x(from), y(g0)), Offset(x(to), y(g1)), AppColors.clay.withValues(alpha: .55));
    }

    final line = Paint()
      ..color = AppColors.text
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    if (pts.length > 1) {
      final path = Path()..moveTo(x(pts.first.$1), y(pts.first.$2));
      for (final p in pts.skip(1)) {
        path.lineTo(x(p.$1), y(p.$2));
      }
      canvas.drawPath(path, line);
    }
    final dot = Paint()..color = AppColors.clay;
    final ring = Paint()..color = AppColors.surface;
    for (final p in pts) {
      canvas.drawCircle(Offset(x(p.$1), y(p.$2)), 4.5, ring);
      canvas.drawCircle(Offset(x(p.$1), y(p.$2)), 3.2, dot);
    }
  }

  void _dash(Canvas c, Offset a, Offset b, Color color) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    final len = (b - a).distance;
    if (len == 0) return;
    final dir = (b - a) / len;
    for (var t = 0.0; t < len; t += 9) {
      c.drawLine(a + dir * t, a + dir * math.min(t + 5, len), p);
    }
  }

  @override
  bool shouldRepaint(_WeightPainter o) => true;
}

/// Daily step bars with a goal line. [values] oldest first; null = no data.
class StepBars extends StatelessWidget {
  const StepBars(
      {super.key, required this.days, required this.values, required this.goal, this.height = 150, this.selected, this.onSelect});
  final List<int> days;
  final List<int?> values;
  final int goal;
  final double height;

  /// Highlighted day, and a callback when a bar is tapped or dragged over.
  final int? selected;
  final ValueChanged<int>? onSelect;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        void pick(Offset p) {
          if (onSelect == null || days.isEmpty) return;
          final i = (p.dx / c.maxWidth * days.length).floor().clamp(0, days.length - 1);
          onSelect!(days[i]);
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => pick(d.localPosition),
          onHorizontalDragUpdate: (d) => pick(d.localPosition),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(painter: _StepPainter(days, values, goal, selected)),
          ),
        );
      });
}

class _StepPainter extends CustomPainter {
  _StepPainter(this.days, this.values, this.goal, this.selected);
  final List<int> days;
  final List<int?> values;
  final int goal;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    const bottom = 18.0;
    final h = size.height - bottom;
    final hi = math.max(goal * 1.15, values.whereType<int>().fold<int>(0, math.max).toDouble());
    final n = values.length;
    final slot = size.width / n;
    final bw = math.min(18.0, slot * 0.62);
    for (var i = 0; i < n; i++) {
      final v = values[i];
      final cx = slot * i + slot / 2;
      final bh = v == null ? 0.0 : (v / hi * h).clamp(v > 0 ? 3.0 : 0.0, h);
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(cx - bw / 2, h - bh, bw, bh), const Radius.circular(5));
      final bg = RRect.fromRectAndRadius(Rect.fromLTWH(cx - bw / 2, 0, bw, h), const Radius.circular(5));
      final sel = selected == days[i];
      canvas.drawRRect(bg, Paint()..color = sel ? AppColors.line : AppColors.empty.withValues(alpha: .6));
      if (bh > 0) {
        final c = v! >= goal ? AppColors.olive : AppColors.clay;
        canvas.drawRRect(r, Paint()..color = selected == null || sel ? c : c.withValues(alpha: .55));
      }
      if (n <= 14 || i % 2 == (n - 1) % 2) {
        final t = dayDate(days[i]);
        final tp = TextPainter(
          text: TextSpan(text: n <= 7 ? weekdayShort[t.weekday - 1][0] : '${t.day}', style: ui(9.5,
                  color: sel ? AppColors.text : AppColors.faint, weight: sel ? FontWeight.w700 : FontWeight.w500)),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, h + 5));
      }
    }
    final gy = h - goal / hi * h;
    final p = Paint()
      ..color = AppColors.text.withValues(alpha: .45)
      ..strokeWidth = 1.2;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, gy), Offset(math.min(x + 4, size.width), gy), p);
    }
  }

  @override
  bool shouldRepaint(_StepPainter o) => true;
}
