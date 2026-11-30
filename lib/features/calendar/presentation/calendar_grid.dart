import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/utils/local_date.dart';
import '../../tasks/presentation/date_labels.dart';
import '../domain/calendar_month.dart';
import '../domain/calendar_repository.dart';

class CalendarGrid extends StatelessWidget {
  const CalendarGrid({
    super.key,
    required this.month,
    required this.selected,
    required this.today,
    required this.summaries,
    required this.onSelected,
    this.summariesKnown = true,
  });
  final CalendarMonth month;
  final LocalDate selected;
  final LocalDate today;
  final Map<LocalDate, CalendarDaySummary> summaries;
  final ValueChanged<LocalDate> onSelected;
  final bool summariesKnown;

  @override
  Widget build(BuildContext context) {
    final colors = DayflowColors.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final cells = month.cells;
    return Column(
      children: [
        Row(
          children: [
            for (final label in [
              'Mon',
              'Tue',
              'Wed',
              'Thu',
              'Fri',
              'Sat',
              'Sun',
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Semantics(
                    label: label,
                    excludeSemantics: true,
                    child: Text(
                      scale > 1.5 ? label.substring(0, 1) : label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontSize: 11),
                    ),
                  ),
                ),
              ),
          ],
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final cellWidth = constraints.maxWidth / 7;
            final height = (48 * scale.clamp(1, 2)).toDouble();
            return Column(
              children: [
                for (var row = 0; row < cells.length ~/ 7; row++)
                  Row(
                    children: [
                      for (var column = 0; column < 7; column++)
                        SizedBox(
                          width: cellWidth,
                          height: height,
                          child: cells[row * 7 + column] == null
                              ? const SizedBox.shrink()
                              : _CalendarDay(
                                  date: cells[row * 7 + column]!,
                                  inMonth: month.contains(
                                    cells[row * 7 + column]!,
                                  ),
                                  selected: cells[row * 7 + column] == selected,
                                  today: cells[row * 7 + column] == today,
                                  summary: summaries[cells[row * 7 + column]],
                                  summaryKnown: summariesKnown,
                                  diameter: math.min(
                                    cellWidth - 3,
                                    40 * scale.clamp(1, 1.4),
                                  ),
                                  onTap: () =>
                                      onSelected(cells[row * 7 + column]!),
                                ),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 18,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            _legend(context, const CalendarMarker(), 'Tasks'),
            _legend(context, const CalendarMarker(note: true), 'Notes'),
          ],
        ),
        const SizedBox(height: 12),
        Divider(color: colors.divider),
      ],
    );
  }

  Widget _legend(BuildContext context, Widget marker, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(child: marker),
      const SizedBox(width: 6),
      Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11),
      ),
    ],
  );
}

class CalendarMarker extends StatelessWidget {
  const CalendarMarker({super.key, this.note = false, this.selected = false});
  final bool note;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = selected
        ? DayflowColors.of(context).onAction
        : note
        ? (dark ? const Color(0xFF72D7CB) : const Color(0xFF258C83))
        : Theme.of(context).colorScheme.primary;
    final shape = Container(
      width: 4,
      height: 4,
      decoration: BoxDecoration(
        color: color,
        shape: note ? BoxShape.rectangle : BoxShape.circle,
      ),
    );
    return note ? Transform.rotate(angle: math.pi / 4, child: shape) : shape;
  }
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay({
    required this.date,
    required this.inMonth,
    required this.selected,
    required this.today,
    required this.summary,
    required this.summaryKnown,
    required this.diameter,
    required this.onTap,
  });
  final LocalDate date;
  final bool inMonth;
  final bool selected;
  final bool today;
  final CalendarDaySummary? summary;
  final bool summaryKnown;
  final double diameter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = DayflowColors.of(context);
    final taskCount = summary?.taskCount ?? 0;
    final noteCount = summary?.noteCount ?? 0;
    return Semantics(
      key: ValueKey('calendar-day-$date'),
      selected: selected,
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      label:
          '${MaterialLocalizations.of(context).formatFullDate(calendarDateTime(date))}'
          '${today ? ', today' : ''}${summaryKnown ? ', $taskCount ${taskCount == 1 ? 'task' : 'tasks'}, '
                    '$noteCount ${noteCount == 1 ? 'note' : 'notes'}' : ', activity indicators unavailable'}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Center(
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : DayflowMotion.interaction,
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: selected
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [colors.actionStart, colors.actionEnd],
                      )
                    : null,
                border: !selected && today
                    ? Border.all(color: colors.lavender, width: 1.5)
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${date.day}',
                        maxLines: 1,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontSize: 14,
                              height: 1.1,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? colors.onAction
                                  : inMonth
                                  ? colors.text
                                  : colors.secondaryText,
                            ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 5,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (taskCount > 0)
                          CalendarMarker(
                            key: ValueKey('task-marker-$date'),
                            selected: selected,
                          ),
                        if (taskCount > 0 && noteCount > 0)
                          const SizedBox(width: 4),
                        if (noteCount > 0)
                          CalendarMarker(
                            key: ValueKey('note-marker-$date'),
                            note: true,
                            selected: selected,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
