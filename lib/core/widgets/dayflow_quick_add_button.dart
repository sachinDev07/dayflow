import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/design_tokens.dart';

class DayflowQuickAddButton extends StatelessWidget {
  const DayflowQuickAddButton({
    super.key,
    required this.onPressed,
    this.tooltip = 'Quick Add',
    this.icon = LucideIcons.plus,
  });
  final VoidCallback? onPressed;
  final String tooltip;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = DayflowColors.of(context);
    return FloatingActionButton(
      shape: const CircleBorder(),
      tooltip: tooltip,
      backgroundColor: colors.actionEnd,
      foregroundColor: colors.onAction,
      onPressed: onPressed,
      child: Ink(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.lavender, colors.actionStart, colors.actionEnd],
          ),
        ),
        child: SizedBox.expand(child: Icon(icon, size: 30)),
      ),
    );
  }
}
