import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../../tasks/domain/daily_tasks.dart';

class DailyProgress extends StatelessWidget {
  const DailyProgress({
    super.key,
    required this.tasks,
    required this.isToday,
    this.onViewTasks,
  });
  final DailyTasks tasks;
  final bool isToday;
  final VoidCallback? onViewTasks;

  @override
  Widget build(BuildContext context) {
    final colors = DayflowColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final ringSize = (76 + 26 * (scale - 1).clamp(0, 2)).toDouble();
    final ring = SizedBox.square(
      dimension: ringSize,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: tasks.fraction),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : DayflowMotion.interaction,
        builder: (context, value, child) =>
            CustomPaint(painter: _ProgressRing(value, colors), child: child),
        child: Center(
          child: Text(
            '${tasks.percentage}%',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 18,
              letterSpacing: -.7,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
    final details = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isToday ? 'Today’s progress' : 'Daily progress',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          '${tasks.completed.length} of ${tasks.total} tasks completed',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
        ),
      ],
    );
    return Semantics(
      label:
          '${tasks.percentage}% complete, ${tasks.completed.length} of ${tasks.total} tasks completed',
      button: onViewTasks != null,
      onTap: onViewTasks,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? [const Color(0xFF29243B), const Color(0xFF211C32)]
                  : const [Color(0xFFF5EFFF), Color(0xFFEDE2FF)],
            ),
          ),
          child: InkWell(
            onTap: onViewTasks,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (scale > 1.5 && constraints.maxWidth < 400) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [ring, const SizedBox(height: 16), details],
                    );
                  }
                  return Row(
                    children: [
                      ring,
                      Container(
                        width: 1,
                        height: 40,
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        color: dark ? colors.divider : const Color(0xFFD6C5F8),
                      ),
                      Expanded(child: details),
                      if (onViewTasks != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Icon(
                            LucideIcons.chevronRight,
                            size: 21,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressRing extends CustomPainter {
  const _ProgressRing(this.fraction, this.colors);
  final double fraction;
  final DayflowColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = (Offset.zero & size).deflate(4);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = colors.lavender.withValues(alpha: .28);
    canvas.drawCircle(bounds.center, bounds.width / 2, paint);
    if (fraction == 0) return;
    paint.color = Colors.white;
    paint.shader = SweepGradient(
      startAngle: -math.pi / 2,
      endAngle: 3 * math.pi / 2,
      colors: [colors.lavender, colors.purple, colors.actionEnd],
      transform: const GradientRotation(-math.pi / 2),
    ).createShader(bounds);
    canvas.drawArc(bounds, -math.pi / 2, math.pi * 2 * fraction, false, paint);
  }

  @override
  bool shouldRepaint(_ProgressRing oldDelegate) =>
      fraction != oldDelegate.fraction || colors != oldDelegate.colors;
}
