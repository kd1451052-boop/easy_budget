import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../settings_provider.dart';
import '../category_localization.dart';

/// Holds aggregated data for a single expense category slice in the Callout Pie Chart.
class ExpenseSliceData {
  final String category;
  final double value;
  final double percentage;
  final IconData icon;
  final Color color;

  const ExpenseSliceData({
    required this.category,
    required this.value,
    required this.percentage,
    required this.icon,
    required this.color,
  });
}

/// Holds the computed geometry for a slice and its inside badge or outside leader-line callout.
class _PlacedSlice {
  final ExpenseSliceData data;
  final double startAngle;
  final double sweepAngle;
  final bool isInside;
  final bool isRightSide;
  final Offset rimPoint;
  final Offset elbowPoint;
  final Offset tickEndPoint;
  final Offset insideCenter;

  const _PlacedSlice({
    required this.data,
    required this.startAngle,
    required this.sweepAngle,
    required this.isInside,
    required this.isRightSide,
    required this.rimPoint,
    required this.elbowPoint,
    required this.tickEndPoint,
    required this.insideCenter,
  });
}

/// Renders a solid pie chart where:
/// - Large slices display their category icon + percentage inside the slice.
/// - Small slices use angled leader callout lines pointing outside the pie to
///   automatically spaced-out category icon + percentage badges so icons never squish together.
class CalloutPieChart extends StatelessWidget {
  final List<ExpenseSliceData> slices;
  final String currencySymbol;

  const CalloutPieChart({
    super.key,
    required this.slices,
    required this.currencySymbol,
  });

  String _formatPct(double pct) {
    if (pct >= 10) {
      return '${pct.toStringAsFixed(1)}%';
    } else if (pct >= 0.1) {
      return '${pct.toStringAsFixed(1)}%';
    }
    return '<0.1%';
  }

  List<_PlacedSlice> _computeLayout(Size size) {
    final total = slices.fold<double>(0.0, (s, item) => s + item.value);
    if (total <= 0 || slices.isEmpty) return const [];

    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width * 0.25, size.height * 0.35);

    double currentAngle = -math.pi / 2; // Start at 12 o'clock
    final List<_PlacedSlice> initial = [];

    for (final s in slices) {
      final sweep = (s.value / total) * 2 * math.pi;
      final mid = currentAngle + sweep / 2;
      final isSingle = slices.length == 1;
      // Place inside if the slice is wide enough (>= ~10.5% of the circle)
      final isInside = isSingle || sweep >= 0.66;
      final isRight = math.cos(mid) >= 0;

      final insideDist = isSingle ? 0.0 : radius * 0.56;
      final insidePos =
          center + Offset(math.cos(mid), math.sin(mid)) * insideDist;

      final rimPos =
          center + Offset(math.cos(mid), math.sin(mid)) * (radius * 0.98);
      final rawElbow =
          center + Offset(math.cos(mid), math.sin(mid)) * (radius + 14.0);

      initial.add(
        _PlacedSlice(
          data: s,
          startAngle: currentAngle,
          sweepAngle: sweep,
          isInside: isInside,
          isRightSide: isRight,
          rimPoint: rimPos,
          elbowPoint: rawElbow,
          tickEndPoint: rawElbow,
          insideCenter: insidePos,
        ),
      );
      currentAngle += sweep;
    }

    // Separate outside callouts into left and right groups and resolve vertical collisions
    final List<int> rightIndices = [];
    final List<int> leftIndices = [];
    for (int i = 0; i < initial.length; i++) {
      if (!initial[i].isInside) {
        if (initial[i].isRightSide) {
          rightIndices.add(i);
        } else {
          leftIndices.add(i);
        }
      }
    }

    void resolveSide(List<int> indices, {required bool isRight}) {
      if (indices.isEmpty) return;
      indices.sort(
        (a, b) =>
            initial[a].elbowPoint.dy.compareTo(initial[b].elbowPoint.dy),
      );

      const double minGap = 30.0;
      const double topBound = 16.0;
      final double bottomBound = math.max(topBound, size.height - 16.0);

      final List<double> ys = indices
          .map((idx) => initial[idx].elbowPoint.dy.clamp(topBound, bottomBound))
          .toList();

      // Top-down pass to push overlapping badges down
      for (int i = 1; i < ys.length; i++) {
        if (ys[i] - ys[i - 1] < minGap) {
          ys[i] = ys[i - 1] + minGap;
        }
      }

      // Clamp bottom and run bottom-up pass to keep within card height
      if (ys.last > bottomBound) {
        ys[ys.length - 1] = bottomBound;
        for (int i = ys.length - 2; i >= 0; i--) {
          if (ys[i + 1] - ys[i] < minGap) {
            ys[i] = math.max(topBound, ys[i + 1] - minGap);
          }
        }
      }

      for (int k = 0; k < indices.length; k++) {
        final idx = indices[k];
        final item = initial[idx];
        final adjustedY = ys[k];
        final dy = (adjustedY - center.dy).abs();
        final outerClearRadius = radius + 12.0;
        final minHorizontal = dy < outerClearRadius
            ? math.sqrt(outerClearRadius * outerClearRadius - dy * dy)
            : 10.0;

        final double elbowX = isRight
            ? math.max(item.elbowPoint.dx, center.dx + minHorizontal)
            : math.min(item.elbowPoint.dx, center.dx - minHorizontal);

        const double tickLen = 10.0;
        final double tickEndX = isRight ? elbowX + tickLen : elbowX - tickLen;

        initial[idx] = _PlacedSlice(
          data: item.data,
          startAngle: item.startAngle,
          sweepAngle: item.sweepAngle,
          isInside: false,
          isRightSide: isRight,
          rimPoint: item.rimPoint,
          elbowPoint: Offset(elbowX, adjustedY),
          tickEndPoint: Offset(tickEndX, adjustedY),
          insideCenter: item.insideCenter,
        );
      }
    }

    resolveSide(rightIndices, isRight: true);
    resolveSide(leftIndices, isRight: false);

    return initial;
  }

  void _showSliceTooltip(BuildContext context, ExpenseSliceData slice) {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final label = getLocalizedCategory(context, slice.category);
    final formatted = '$currencySymbol${settings.formatAmount(slice.value)}';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          content: Row(
            children: [
              Icon(slice.icon, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$label: $formatted (${_formatPct(slice.percentage)})',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lineColor = isDark ? Colors.white70 : Colors.black87;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final placed = _computeLayout(size);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            CustomPaint(
              size: size,
              painter: _CalloutPiePainter(
                placedSlices: placed,
                dividerColor: Theme.of(context).cardColor,
                leaderLineColor: lineColor,
              ),
            ),
            for (final p in placed)
              if (p.isInside)
                Positioned(
                  left: p.insideCenter.dx - 24,
                  top: p.insideCenter.dy - 22,
                  width: 48,
                  height: 44,
                  child: GestureDetector(
                    onTap: () => _showSliceTooltip(context, p.data),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Icon(
                            p.data.icon,
                            color: p.data.color,
                            size: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatPct(p.data.percentage),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            shadows: [
                              Shadow(
                                color: Colors.black54,
                                blurRadius: 3,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Positioned(
                  left: p.isRightSide
                      ? p.tickEndPoint.dx + 2
                      : p.tickEndPoint.dx - 68,
                  top: p.tickEndPoint.dy - 14,
                  width: 66,
                  height: 28,
                  child: GestureDetector(
                    onTap: () => _showSliceTooltip(context, p.data),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: p.isRightSide
                          ? MainAxisAlignment.start
                          : MainAxisAlignment.end,
                      children: [
                        if (!p.isRightSide) ...[
                          Flexible(
                            child: Text(
                              _formatPct(p.data.percentage),
                              maxLines: 1,
                              overflow: TextOverflow.visible,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: p.data.color.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: p.data.color.withValues(alpha: 0.6),
                              width: 1.2,
                            ),
                          ),
                          child: Icon(
                            p.data.icon,
                            color: p.data.color,
                            size: 14,
                          ),
                        ),
                        if (p.isRightSide) ...[
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              _formatPct(p.data.percentage),
                              maxLines: 1,
                              overflow: TextOverflow.visible,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}

/// CustomPainter that draws the solid pie slices and the outside callout leader lines.
class _CalloutPiePainter extends CustomPainter {
  final List<_PlacedSlice> placedSlices;
  final Color dividerColor;
  final Color leaderLineColor;

  const _CalloutPiePainter({
    required this.placedSlices,
    required this.dividerColor,
    required this.leaderLineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (placedSlices.isEmpty) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width * 0.25, size.height * 0.35);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final fillPaint = Paint()..style = PaintingStyle.fill;
    final dividerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = dividerColor
      ..strokeWidth = 1.5;

    for (final s in placedSlices) {
      fillPaint.color = s.data.color;
      canvas.drawArc(rect, s.startAngle, s.sweepAngle, true, fillPaint);
      if (placedSlices.length > 1) {
        canvas.drawArc(rect, s.startAngle, s.sweepAngle, true, dividerPaint);
      }
    }

    // Draw callout leader lines (radial stem + horizontal tick) for small slices
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = leaderLineColor
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final s in placedSlices) {
      if (s.isInside) continue;
      final path = Path()
        ..moveTo(s.rimPoint.dx, s.rimPoint.dy)
        ..lineTo(s.elbowPoint.dx, s.elbowPoint.dy)
        ..lineTo(s.tickEndPoint.dx, s.tickEndPoint.dy);
      canvas.drawPath(path, linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CalloutPiePainter oldDelegate) {
    return oldDelegate.placedSlices != placedSlices ||
        oldDelegate.dividerColor != dividerColor ||
        oldDelegate.leaderLineColor != leaderLineColor;
  }
}
