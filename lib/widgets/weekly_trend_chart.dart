import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Grafik garis halus + area gradien untuk tren kehadiran mingguan.
/// [values] bernilai null untuk hari yang belum berlangsung.
class WeeklyTrendChart extends StatelessWidget {
  final List<String> labels;
  final List<int?> values;
  final int highlightIndex;
  final double height;

  const WeeklyTrendChart({
    super.key,
    required this.labels,
    required this.values,
    required this.highlightIndex,
    this.height = 130,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _TrendPainter(values, highlightIndex),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: List.generate(labels.length, (i) {
            final v = values[i];
            final active = i == highlightIndex;
            return Expanded(
              child: Text(
                '${labels[i]} (${v ?? '-'})',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.visible,
                softWrap: false,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                  color: active
                      ? AppColors.primaryGreen
                      : (Theme.of(context).brightness == Brightness.dark
                          ? Colors.white60
                          : const Color(0xFF3F4A44)),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<int?> values;
  final int highlight;
  _TrendPainter(this.values, this.highlight);

  @override
  void paint(Canvas canvas, Size size) {
    final n = values.length;
    if (n == 0) return;
    final colW = size.width / n;
    const topPad = 16.0;
    const bottomPad = 14.0;
    final h = size.height - topPad - bottomPad;

    // Garis bantu putus-putus
    final grid = Paint()
      ..color = AppColors.primaryGreen.withValues(alpha: 0.22)
      ..strokeWidth = 1;
    for (final f in [0.30, 0.72]) {
      final y = topPad + h * f;
      double x = 0;
      while (x < size.width) {
        canvas.drawLine(Offset(x, y), Offset(x + 5, y), grid);
        x += 9;
      }
    }

    final known = <int>[
      for (int i = 0; i < n; i++)
        if (values[i] != null) i
    ];
    if (known.isEmpty) return;

    final nums = known.map((i) => values[i]!.toDouble()).toList();
    var lo = nums.reduce((a, b) => a < b ? a : b);
    var hi = nums.reduce((a, b) => a > b ? a : b);
    if (hi - lo < 1) {
      lo -= 1;
      hi += 1;
    }
    Offset pt(int i) {
      final t = (values[i]! - lo) / (hi - lo);
      return Offset((i + 0.5) * colW, topPad + h * (1 - t));
    }

    final pts = known.map(pt).toList();

    // Kurva Catmull-Rom -> Bezier
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 0; i < pts.length - 1; i++) {
      final p0 = i == 0 ? pts[i] : pts[i - 1];
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final p3 = i + 2 < pts.length ? pts[i + 2] : p2;
      final c1 = Offset(p1.dx + (p2.dx - p0.dx) / 6,
          p1.dy + (p2.dy - p0.dy) / 6);
      final c2 = Offset(p2.dx - (p3.dx - p1.dx) / 6,
          p2.dy - (p3.dy - p1.dy) / 6);
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }

    if (pts.length > 1) {
      final fill = Path.from(path)
        ..lineTo(pts.last.dx, size.height)
        ..lineTo(pts.first.dx, size.height)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.primaryGreen.withValues(alpha: 0.20),
              AppColors.primaryGreen.withValues(alpha: 0.02),
            ],
          ).createShader(Offset.zero & size),
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.primaryGreen
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    for (final i in known) {
      final p = pt(i);
      final isHi = i == highlight;
      canvas.drawCircle(
          p, 6, Paint()..color = isHi ? AppColors.primaryGreen : Colors.white);
      if (!isHi) {
        canvas.drawCircle(
            p,
            6,
            Paint()
              ..color = AppColors.primaryGreen
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.values != values || old.highlight != highlight;
}
