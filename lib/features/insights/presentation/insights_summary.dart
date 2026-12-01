import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../domain/insights_report.dart';
import '../domain/insights_range.dart';

class InsightsSummary extends StatelessWidget {
  const InsightsSummary({super.key, required this.report});
  final InsightsReport report;
  @override
  Widget build(BuildContext context) {
    final colors = DayflowColors.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final day = report.request.period == InsightsPeriod.day;
    final month = report.request.period == InsightsPeriod.month;
    final percentage = report.rate == null
        ? '—'
        : '${(report.rate! * 100).round()}%';
    final ring = Semantics(
      label: report.rate == null
          ? 'No scheduled tasks'
          : '$percentage of scheduled tasks complete',
      child: SizedBox.square(
        dimension:
            78 +
            26 *
                (MediaQuery.textScalerOf(context).scale(14) / 14 - 1).clamp(
                  0,
                  2,
                ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: report.rate ?? 0,
                strokeWidth: 7,
                color: primary,
                backgroundColor: colors.lavender.withValues(alpha: .25),
              ),
            ),
            Text(
              percentage,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: colors.text,
              ),
            ),
          ],
        ),
      ),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Scheduled progress',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 5),
        Text(
          '${report.done} of ${report.planned} scheduled tasks complete',
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
    return Column(
      children: [
        if (day) ...[
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: colors.accentSurface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  MediaQuery.textScalerOf(context).scale(14) > 21 &&
                      constraints.maxWidth < 400
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [ring, const SizedBox(height: 18), details],
                    )
                  : Row(
                      children: [
                        ring,
                        const SizedBox(width: 20),
                        Expanded(child: details),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final columns = scale > 1.5
                ? 1
                : day && constraints.maxWidth >= 330
                ? 3
                : 2;
            final cells = [
              (
                LucideIcons.circleCheck,
                '${report.finished}',
                'Finished',
                'By completion date',
              ),
              if (day)
                (
                  LucideIcons.circle,
                  '${report.pending}',
                  'Pending',
                  'Scheduled through this date',
                ),
              if (!day && !month)
                (
                  LucideIcons.calendarCheck,
                  '${report.activeDays}',
                  'Active days',
                  'Days with finished tasks',
                ),
              if (day || !month)
                (
                  LucideIcons.calendar,
                  '${report.planned}',
                  'Planned',
                  'Scheduled task count',
                ),
              if (month)
                (
                  LucideIcons.chartNoAxesCombined,
                  percentage,
                  'Completion',
                  '${report.done}/${report.planned} scheduled tasks',
                ),
              if (!day && !month)
                (
                  LucideIcons.chartNoAxesCombined,
                  report.averageRate == null
                      ? '—'
                      : '${(100 * report.averageRate!).round()}%',
                  'Avg. completion',
                  'Days with scheduled tasks',
                ),
            ];
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: cells
                  .map(
                    (cell) => SizedBox(
                      width:
                          (constraints.maxWidth - 12 * (columns - 1)) / columns,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: colors.divider.withValues(alpha: .55),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(cell.$1, size: 20, color: primary),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    cell.$2,
                                    style: TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w800,
                                      color: colors.text,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              cell.$3,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colors.text,
                              ),
                            ),
                            Semantics(
                              label: cell.$4,
                              child: const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}
