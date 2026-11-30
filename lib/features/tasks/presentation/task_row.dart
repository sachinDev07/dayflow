import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/design_tokens.dart';
import '../../settings/domain/category_entity.dart';
import '../domain/task_entity.dart';
import 'date_labels.dart';

class TaskRow extends StatelessWidget {
  const TaskRow({
    super.key,
    required this.task,
    required this.busy,
    required this.onToggle,
    required this.onEdit,
    this.category,
  });
  final TaskEntity task;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final CategoryEntity? category;

  @override
  Widget build(BuildContext context) {
    final colors = DayflowColors.of(context);
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final metadataTime = task.isCompleted && task.completedAt != null
        ? DateTime.fromMillisecondsSinceEpoch(task.completedAt!)
        : task.reminder?.utc.toLocal();
    final badges = <Widget>[
      if (task.priority != null)
        _TaskBadge(
          label: priorityLabel(task.priority!.name),
          priority: task.priority,
        ),
      if (category != null)
        _TaskBadge(label: category!.name, categoryColor: category!.color),
    ];
    final title = Text(
      task.title,
      style: theme.textTheme.titleMedium?.copyWith(
        fontSize: 15,
        height: 1.35,
        fontWeight: FontWeight.w600,
        color: task.isCompleted ? colors.secondaryText : colors.text,
        decoration: task.isCompleted ? TextDecoration.lineThrough : null,
      ),
    );
    return Container(
      margin: EdgeInsets.only(bottom: task.isCompleted ? 7 : 0),
      decoration: BoxDecoration(
        color: task.isCompleted
            ? colors.accentSurface.withValues(alpha: .45)
            : Colors.transparent,
        borderRadius: task.isCompleted ? BorderRadius.circular(14) : null,
        border: task.isCompleted
            ? null
            : Border(bottom: BorderSide(color: colors.divider)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Semantics(
            label: '${task.isCompleted ? 'Reopen' : 'Complete'} ${task.title}',
            checked: task.isCompleted,
            child: IconButton(
              key: ValueKey('toggle-${task.id}'),
              tooltip: task.isCompleted ? 'Reopen task' : 'Complete task',
              onPressed: busy ? null : onToggle,
              icon: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : DayflowMotion.interaction,
                width: 25,
                height: 25,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: task.isCompleted
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [colors.actionStart, colors.actionEnd],
                        )
                      : null,
                  border: task.isCompleted
                      ? null
                      : Border.all(
                          color: colors.secondaryText.withValues(alpha: .65),
                          width: 1.8,
                        ),
                ),
                child: task.isCompleted
                    ? Icon(LucideIcons.check, size: 17, color: colors.onAction)
                    : null,
              ),
            ),
          ),
          Expanded(
            child: Tooltip(
              message: 'Edit task',
              child: InkWell(
                key: ValueKey('edit-${task.id}'),
                onTap: busy ? null : onEdit,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(2, 10, 8, 10),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final inlineBadges =
                          scale <= 1.3 && constraints.maxWidth >= 260;
                      final details = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          title,
                          if (metadataTime != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  Icon(
                                    task.isCompleted
                                        ? LucideIcons.clock3
                                        : LucideIcons.calendarDays,
                                    size: 12,
                                    color: colors.secondaryText,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      MaterialLocalizations.of(
                                        context,
                                      ).formatTimeOfDay(
                                        TimeOfDay.fromDateTime(metadataTime),
                                        alwaysUse24HourFormat:
                                            MediaQuery.alwaysUse24HourFormatOf(
                                              context,
                                            ),
                                      ),
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(fontSize: 12, height: 1.3),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (!inlineBadges && badges.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: badges,
                              ),
                            ),
                        ],
                      );
                      return ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 30),
                        child: Row(
                          children: [
                            Expanded(child: details),
                            if (inlineBadges && badges.isNotEmpty) ...[
                              const SizedBox(width: 10),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 116,
                                ),
                                child: Wrap(
                                  alignment: WrapAlignment.end,
                                  spacing: 4,
                                  runSpacing: 4,
                                  children: badges,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskBadge extends StatelessWidget {
  const _TaskBadge({required this.label, this.priority, this.categoryColor});
  final String label;
  final TaskPriority? priority;
  final int? categoryColor;

  @override
  Widget build(BuildContext context) {
    final colors = DayflowColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tone = switch (priority) {
      TaskPriority.high =>
        dark ? const Color(0xFFFFA1B0) : const Color(0xFFA82443),
      TaskPriority.medium =>
        dark ? const Color(0xFFF7D389) : const Color(0xFF785008),
      TaskPriority.low =>
        dark ? const Color(0xFF9CCBFF) : const Color(0xFF235991),
      null => colors.text,
    };
    final background = categoryColor != null
        ? Color(0xFF000000 | categoryColor!).withValues(alpha: dark ? .23 : .16)
        : switch (priority) {
            TaskPriority.high =>
              dark ? const Color(0xFF46222E) : const Color(0xFFFFE3EA),
            TaskPriority.medium =>
              dark ? const Color(0xFF3B301B) : const Color(0xFFFFF0CF),
            _ => dark ? const Color(0xFF1C2F47) : const Color(0xFFE3F0FF),
          };
    return Semantics(
      label: priority == null ? 'Category: $label' : '$label priority',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: tone,
            fontSize: 11,
            fontWeight: FontWeight.w500,
            height: 1.3,
          ),
        ),
      ),
    );
  }
}
