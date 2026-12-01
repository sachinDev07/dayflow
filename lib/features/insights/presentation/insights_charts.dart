import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../domain/insights_report.dart';

final class InsightPoint {
  const InsightPoint(this.label, this.description, this.value);
  final String label;
  final String description;
  final double? value;
}

/// Labels and data access remain widgets; painting is limited to the graph.
class InsightsChart extends StatefulWidget {
  const InsightsChart({
    super.key,
    required this.points,
    this.percent = false,
    required this.onViewData,
  });
  final List<InsightPoint> points;
  final bool percent;
  final VoidCallback onViewData;
  @override
  State<InsightsChart> createState() => _InsightsChartState();
}

class _InsightsChartState extends State<InsightsChart> {
  int? _selected;
  @override
  void didUpdateWidget(covariant InsightsChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    _selected = null;
  }

  String valueLabel(InsightPoint point) => point.value == null
      ? 'No value'
      : widget.percent
      ? '${(point.value! * 100).round()}%'
      : '${point.value!.round()} finished';
  @override
  Widget build(BuildContext context) {
    final colors = DayflowColors.of(context);
    final points = widget.points;
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final selected = _selected == null ? null : points[_selected!];
    final maximum = widget.percent
        ? 1.0
        : math.max(1.0, points.fold(0.0, (v, p) => math.max(v, p.value ?? 0)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (selected != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '${selected.description}: ${valueLabel(selected)}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = math.max(
              constraints.maxWidth,
              points.length * 46.0 * scale.clamp(1, 2),
            );
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: width,
                child: Column(
                  children: [
                    ExcludeSemantics(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            widget.percent ? '100%' : '${maximum.ceil()} tasks',
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.secondaryText,
                            ),
                          ),
                          Text(
                            widget.percent ? '0–100%' : '0–${maximum.ceil()}',
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      label:
                          '${widget.percent ? 'Daily completion percentages' : 'Finished task counts'}. ${points.map((p) => '${p.description}: ${valueLabel(p)}').join('. ')}',
                      button: true,
                      onTap: widget.onViewData,
                      excludeSemantics: true,
                      child: GestureDetector(
                        onTapUp: (details) => setState(
                          () => _selected =
                              (details.localPosition.dx /
                                      (width / points.length))
                                  .floor()
                                  .clamp(0, points.length - 1),
                        ),
                        child: SizedBox(
                          height: 150,
                          width: width,
                          child: CustomPaint(
                            painter: _ChartPainter(
                              points,
                              colors,
                              maximum,
                              widget.percent,
                              _selected ??
                                  points.lastIndexWhere((p) => p.value != null),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: points
                          .map(
                            (p) => Expanded(
                              child: Text(
                                p.label,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colors.secondaryText,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: widget.onViewData,
          child: const Text('View chart data'),
        ),
      ],
    );
  }
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter(
    this.points,
    this.colors,
    this.maximum,
    this.line,
    this.selected,
  );
  final List<InsightPoint> points;
  final DayflowColors colors;
  final double maximum;
  final bool line;
  final int? selected;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colors.divider
      ..strokeWidth = 1;
    for (var index = 0; index <= 4; index++) {
      final y = size.height * index / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    final step = size.width / points.length;
    final path = Path();
    var connected = false;
    for (var index = 0; index < points.length; index++) {
      final value = points[index].value;
      if (value == null) {
        connected = false;
        continue;
      }
      final x = step * (index + .5);
      final y = (size.height - 8) * (1 - value / maximum) + 4;
      if (line) {
        if (connected) {
          path.lineTo(x, y);
        } else {
          path.moveTo(x, y);
        }
        connected = true;
        canvas.drawCircle(
          Offset(x, y),
          selected == index ? 5 : 3.5,
          Paint()..color = colors.purple,
        );
        canvas.drawCircle(Offset(x, y), 1.5, Paint()..color = colors.canvas);
      } else {
        final bounds = Rect.fromLTRB(
          x - step * .29,
          y,
          x + step * .29,
          size.height,
        );
        paint
          ..style = PaintingStyle.fill
          ..color = colors.lavender.withValues(alpha: .4);
        if (value > 0) {
          paint.shader = selected == index
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [colors.lavender, colors.purple],
                ).createShader(bounds)
              : null;
          canvas.drawRRect(
            RRect.fromRectAndRadius(bounds, const Radius.circular(5)),
            paint,
          );
          paint.shader = null;
        } else {
          canvas.drawLine(
            Offset(x - 6, size.height - 1),
            Offset(x + 6, size.height - 1),
            Paint()
              ..color = colors.lavender
              ..strokeWidth = 2,
          );
        }
      }
    }
    if (line) {
      canvas.drawPath(
        path,
        Paint()
          ..color = colors.purple
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) => true;
}

class InsightsCategories extends StatelessWidget {
  const InsightsCategories({super.key, required this.categories});
  final List<InsightsCategory> categories;
  @override
  Widget build(BuildContext context) {
    final total = categories.fold(0, (sum, c) => sum + c.count);
    if (total == 0) {
      return const Text('Category patterns will appear as you finish tasks.');
    }
    final visible = categories.length <= 6
        ? categories
        : [
            ...categories.take(5),
            InsightsCategory(
              id: 'other',
              name: 'Other categories',
              color: 0x77758A,
              count: categories.skip(5).fold(0, (sum, c) => sum + c.count),
            ),
          ];
    final ring = Semantics(
      label: '$total ${total == 1 ? 'task' : 'tasks'} finished',
      child: SizedBox.square(
        dimension: 116,
        child: CustomPaint(
          painter: _CategoryPainter(visible, total),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$total',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const Text('Finished', style: TextStyle(fontSize: 11)),
              ],
            ),
          ),
        ),
      ),
    );
    final legend = Column(
      children: visible
          .map(
            (c) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 5, right: 8),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0xFF000000 | c.color),
                        shape: BoxShape.circle,
                      ),
                      child: const SizedBox.square(dimension: 9),
                    ),
                  ),
                  Expanded(
                    child: Text(c.label, style: const TextStyle(fontSize: 12)),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${c.count} · ${(100 * c.count / total).round()}%',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
    return LayoutBuilder(
      builder: (context, constraints) =>
          MediaQuery.textScalerOf(context).scale(14) > 21 ||
              constraints.maxWidth < 320
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [ring, const SizedBox(height: 16), legend],
            )
          : Row(
              children: [
                ring,
                const SizedBox(width: 20),
                Expanded(child: legend),
              ],
            ),
    );
  }
}

class _CategoryPainter extends CustomPainter {
  const _CategoryPainter(this.categories, this.total);
  final List<InsightsCategory> categories;
  final int total;
  @override
  void paint(Canvas canvas, Size size) {
    var start = -math.pi / 2;
    final bounds = (Offset.zero & size).deflate(9);
    for (final category in categories) {
      final angle = 2 * math.pi * category.count / total;
      canvas.drawArc(
        bounds,
        start,
        angle,
        false,
        Paint()
          ..color = Color(0xFF000000 | category.color)
          ..strokeWidth = 14
          ..style = PaintingStyle.stroke,
      );
      start += angle;
    }
  }

  @override
  bool shouldRepaint(covariant _CategoryPainter oldDelegate) =>
      oldDelegate.categories != categories || oldDelegate.total != total;
}
