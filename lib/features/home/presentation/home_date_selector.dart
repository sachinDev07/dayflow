import 'dart:math' as math;

import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/utils/local_date.dart';
import '../../tasks/presentation/date_labels.dart';

/// A full week at normal text sizes; large text wraps without clipping days.
class HomeDateSelector extends StatelessWidget {
  const HomeDateSelector({
    super.key,
    required this.selected,
    required this.today,
    required this.onSelected,
  });
  final LocalDate selected;
  final LocalDate today;
  final ValueChanged<LocalDate> onSelected;

  void _moveWeek(int direction) {
    final result = DateTime.utc(
      selected.year,
      selected.month,
      selected.day + direction * 7,
    );
    if (result.year >= 1 && result.year <= 9999) {
      onSelected(LocalDate.fromDateTime(result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = DayflowColors.of(context);
    final weekday = DateTime.utc(
      selected.year,
      selected.month,
      selected.day,
    ).weekday;
    final start = DateTime.utc(
      selected.year,
      selected.month,
      selected.day - weekday + 1,
    );
    final days = List.generate(7, (index) => start.add(Duration(days: index)))
        .where((date) => date.year >= 1 && date.year <= 9999)
        .map(LocalDate.fromDateTime)
        .toList();
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const ValueKey('home-date-picker'),
                  style: TextButton.styleFrom(
                    foregroundColor: colors.text,
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                    textStyle: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () async {
                    final date = await pickTaskDate(context, selected);
                    if (date != null && context.mounted) onSelected(date);
                  },
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(LucideIcons.chevronDown, size: 18),
                  label: Text(dateLabel(context, selected)),
                ),
              ),
            ),
            TextButton(
              key: const ValueKey('return-today'),
              style: TextButton.styleFrom(
                backgroundColor: colors.accentSurface,
                padding: const EdgeInsets.symmetric(horizontal: 22),
                minimumSize: const Size(72, 36),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: () => onSelected(today),
              child: const Text('Today'),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Semantics(
          hint: 'Swipe left or right to change week. You can also choose any date above.',
          customSemanticsActions: {
            const CustomSemanticsAction(label: 'Previous week'): () =>
                _moveWeek(-1),
            const CustomSemanticsAction(label: 'Next week'): () => _moveWeek(1),
          },
          child: GestureDetector(
            onHorizontalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0).abs() > 100) {
                _moveWeek(details.primaryVelocity! < 0 ? 1 : -1);
              }
            },
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = scale <= 1.3
                    ? 7
                    : scale <= 1.8
                    ? 4
                    : 3;
                final width =
                    (constraints.maxWidth - 6 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 6,
                  runSpacing: 8,
                  children: [
                    for (final day in days)
                      SizedBox(
                        width: width,
                        child: _DayCell(
                          date: day,
                          weekday:
                              weekdays[DateTime.utc(
                                    day.year,
                                    day.month,
                                    day.day,
                                  ).weekday -
                                  1],
                          selected: day == selected,
                          today: day == today,
                          height: math.max(62, 62 * scale),
                          onTap: () => onSelected(day),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.weekday,
    required this.selected,
    required this.today,
    required this.height,
    required this.onTap,
  });
  final LocalDate date;
  final String weekday;
  final bool selected;
  final bool today;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = DayflowColors.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: selected,
      label: '${dateLabel(context, date)}${today ? ', today' : ''}',
      excludeSemantics: true,
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? colors.purple.withValues(alpha: .20)
                  : colors.purple.withValues(alpha: dark ? .03 : .04),
              blurRadius: selected ? 10 : 5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: selected
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [colors.actionStart, colors.actionEnd],
                    )
                  : null,
              color: selected ? null : colors.canvas,
              border: selected ? null : Border.all(color: colors.divider),
            ),
            child: InkWell(
              key: ValueKey('day-$date'),
              onTap: onTap,
              child: SizedBox(
                height: height,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      weekday,
                      maxLines: 1,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 11,
                        height: 1.2,
                        color: selected
                            ? colors.onAction
                            : colors.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${date.day}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 17,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: selected ? colors.onAction : colors.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: today
                            ? (selected
                                  ? colors.onAction
                                  : theme.colorScheme.primary)
                            : Colors.transparent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
