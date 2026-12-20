import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/analytics_calculator.dart';

/// Clean CustomPainter donut chart for category spending shares.
class CategoryDonutChart extends StatelessWidget {
  const CategoryDonutChart({
    super.key,
    required this.slices,
    required this.colors,
    required this.trackColor,
    this.size = 168,
    this.strokeWidth = 28,
  });

  final List<CategorySpending> slices;
  final List<Color> colors;
  final Color trackColor;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Category breakdown chart',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          key: const ValueKey('analytics-donut'),
          painter: _CategoryDonutPainter(
            slices: slices,
            colors: colors,
            trackColor: trackColor,
            strokeWidth: strokeWidth,
          ),
        ),
      ),
    );
  }
}

class _CategoryDonutPainter extends CustomPainter {
  const _CategoryDonutPainter({
    required this.slices,
    required this.colors,
    required this.trackColor,
    required this.strokeWidth,
  });

  final List<CategorySpending> slices;
  final List<Color> colors;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final total = slices.fold<int>(0, (sum, slice) => sum + slice.amountMinor);
    if (total <= 0 || colors.isEmpty) {
      paint.color = trackColor;
      canvas.drawCircle(center, radius, paint);
      return;
    }

    var startAngle = -math.pi / 2;
    for (var index = 0; index < slices.length; index++) {
      final sweepAngle = (slices[index].amountMinor / total) * math.pi * 2;
      if (sweepAngle <= 0) {
        continue;
      }
      paint.color = colors[index % colors.length];
      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _CategoryDonutPainter oldDelegate) {
    return oldDelegate.slices != slices ||
        oldDelegate.colors != colors ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
