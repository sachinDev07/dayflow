import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/design_tokens.dart';
import 'dayflow_button.dart';

/// Lightweight code-drawn checklist artwork; the supplied logo stays unchanged.
class DayflowTaskEmptyState extends StatelessWidget {
  const DayflowTaskEmptyState({
    super.key,
    required this.isToday,
    required this.onAdd,
    this.showAddAction = true,
    this.actionKey = const ValueKey('quick-add'),
  });
  final bool isToday;
  final VoidCallback onAdd;
  final bool showAddAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            width: 150,
            height: 94,
            child: CustomPaint(
              painter: _ChecklistArt(DayflowColors.of(context)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          isToday ? 'No tasks for today' : 'No tasks for this day',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          'A clean slate! Add a task to get started.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
        ),
        if (showAddAction) const SizedBox(height: 16),
        if (showAddAction)
          SizedBox(
            width: 260,
            child: DayflowButton(
              key: actionKey,
              label: 'Add Task',
              icon: LucideIcons.plus,
              onPressed: onAdd,
            ),
          ),
      ],
    ),
  );
}

class _ChecklistArt extends CustomPainter {
  const _ChecklistArt(this.colors);
  final DayflowColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 150, size.height / 94);
    final fill = Paint()..color = colors.accentSurface;
    canvas.drawOval(const Rect.fromLTWH(5, 13, 135, 70), fill);
    fill.color = colors.lavender.withValues(alpha: .20);
    canvas.drawOval(const Rect.fromLTWH(57, 35, 90, 48), fill);
    canvas.save();
    canvas.translate(51, 17);
    canvas.rotate(.09);
    fill.color = colors.canvas;
    final paper = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 66, 69),
      const Radius.circular(9),
    );
    canvas.drawRRect(paper, fill);
    final pen = Paint()
      ..color = colors.lavender
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(paper, pen);
    for (final y in [19.0, 35.0, 51.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(11, y)
          ..lineTo(15, y + 4)
          ..lineTo(21, y - 4),
        pen,
      );
      canvas.drawLine(Offset(31, y), Offset(53, y), pen);
    }
    canvas.restore();
    final accent = Paint()
      ..color = colors.purple.withValues(alpha: .8)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(127, 13), const Offset(134, 7), accent);
    canvas.drawLine(const Offset(137, 25), const Offset(144, 24), accent);
    canvas.drawLine(const Offset(116, 7), const Offset(117, 1), accent);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChecklistArt oldDelegate) => colors != oldDelegate.colors;
}
