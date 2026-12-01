import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/utils/local_date.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/presentation/date_labels.dart';
import '../application/insights_providers.dart';
import '../domain/insights_range.dart';
import '../domain/insights_report.dart';
import 'insights_charts.dart';
import 'insights_details.dart';
import 'insights_summary.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
String _shortDate(LocalDate d) => '${_months[d.month - 1]} ${d.day}';
String _finishedLabel(int count) =>
    '$count ${count == 1 ? 'task' : 'tasks'} finished';
String _rangeText(InsightsRange r) => r.first == r.last
    ? '${_shortDate(r.first)}, ${r.first.year}'
    : '${_shortDate(r.first)}${r.first.year == r.last.year ? '' : ', ${r.first.year}'} – ${_shortDate(r.last)}, ${r.last.year}';

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});
  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen>
    with WidgetsBindingObserver {
  InsightsPeriod _period = InsightsPeriod.day;
  LocalDate? _anchor;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.invalidate(currentTimeProvider);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(currentTimeProvider);
    final today = LocalDate.fromDateTime(now);
    final candidate = _anchor ?? today;
    final anchor = candidate.compareTo(today) > 0 ? today : candidate;
    final request = InsightsRequest(_period, anchor, now);
    final state = ref.watch(insightsProvider(request));
    final colors = DayflowColors.of(context);
    void move(int direction) {
      final next = request.shift(direction);
      if (next != null) setState(() => _anchor = next == today ? null : next);
    }

    Future<void> pickDate() async {
      final picked = await showDatePicker(
        context: context,
        initialDate: calendarDateTime(anchor),
        firstDate: DateTime(1),
        lastDate: calendarDateTime(today),
        helpText: 'Choose a day to explore',
      );
      if (picked != null && mounted) {
        setState(() {
          final day = LocalDate.fromDateTime(picked);
          _anchor = day == today ? null : day;
        });
      }
    }

    final large = MediaQuery.textScalerOf(context).scale(14) > 21;
    final modes = InsightsPeriod.values.map((period) {
      final selected = _period == period;
      return Semantics(
        selected: selected,
        key: ValueKey('insights-${period.name}'),
        child: Material(
          color: selected ? colors.actionEnd : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(
                      colors: [colors.actionStart, colors.actionEnd],
                    )
                  : null,
            ),
            child: InkWell(
              onTap: () => setState(() => _period = period),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 80, minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Center(
                    child: Text(
                      switch (period) {
                        InsightsPeriod.day => 'Day',
                        InsightsPeriod.week => 'Week',
                        InsightsPeriod.month => 'Month',
                      },
                      style: TextStyle(
                        color: selected ? colors.onAction : colors.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }).toList();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          key: const PageStorageKey('insights-scroll'),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Insights',
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: 'How Insights are counted',
                  onPressed: () => showInsightsDefinitions(context),
                  icon: const Icon(LucideIcons.info, size: 21),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text('A little perspective on your progress.'),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(14),
              ),
              child: large
                  ? Wrap(spacing: 8, runSpacing: 4, children: modes)
                  : Row(
                      children: modes
                          .map((mode) => Expanded(child: mode))
                          .toList(),
                    ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous ${_period.name}',
                  onPressed: request.previous == null ? null : () => move(-1),
                  icon: const Icon(LucideIcons.chevronLeft, size: 20),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: pickDate,
                    child: Text(
                      _rangeText(request.range),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next ${_period.name}',
                  onPressed: request.shift(1) == null ? null : () => move(1),
                  icon: const Icon(LucideIcons.chevronRight, size: 20),
                ),
              ],
            ),
            if (_anchor != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() => _anchor = null),
                  child: const Text('Today'),
                ),
              ),
            const SizedBox(height: 12),
            state.when(
              skipLoadingOnRefresh: false,
              skipLoadingOnReload: false,
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, stack) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    const Text(
                      'Couldn’t load Insights. Your tasks are still saved.',
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.invalidate(insightsProvider(request)),
                      child: const Text('Retry Insights'),
                    ),
                  ],
                ),
              ),
              data: (report) =>
                  report.empty ? _empty(context) : _content(context, report),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final colors = DayflowColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(
            LucideIcons.chartNoAxesColumnIncreasing,
            size: 40,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 18),
          Text(
            'Room for a fresh start',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          const Text(
            'No task activity in this period yet. Your Insights will grow as you plan and finish tasks.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          TextButton(
            onPressed: () => context.go('/home'),
            child: const Text('Open Home'),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, InsightsReport report) {
    final request = report.request;
    final colors = DayflowColors.of(context);
    final month = request.period == InsightsPeriod.month;
    final line = request.period == InsightsPeriod.week;
    final points = <InsightPoint>[];
    if (month) {
      final days = request.range.days;
      for (var offset = 0; offset < days.length; offset += 7) {
        final bucket = days.skip(offset).take(7).toList();
        final dates = InsightsRange(bucket.first, bucket.last);
        final sum = report.within(dates).fold(0, (sum, d) => sum + d.finished);
        points.add(
          InsightPoint(
            'W${offset ~/ 7 + 1}',
            '${_shortDate(dates.first)}–${_shortDate(dates.last)}',
            dates.first.compareTo(request.today) > 0 ? null : sum.toDouble(),
          ),
        );
      }
    } else {
      for (final day in report.days.where(
        (d) => request.chartRange.contains(d.date),
      )) {
        final weekday = DateTime.utc(
          day.date.year,
          day.date.month,
          day.date.day,
        ).weekday;
        final future = day.date.compareTo(request.today) > 0;
        points.add(
          InsightPoint(
            _weekdays[weekday - 1],
            '${_shortDate(day.date)}${future ? ', upcoming' : ''}',
            future
                ? null
                : line
                ? day.rate
                : day.finished.toDouble(),
          ),
        );
      }
    }
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 16),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontSize: 16, fontWeight: FontWeight.w800),
      ),
    );
    final comparison = report.comparison;
    final busiest = report.busiestDays;
    final top = report.categories.isEmpty ? null : report.categories.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!month) ...[
          InsightsSummary(report: report),
          const SizedBox(height: 12),
          Text(
            'Scheduled progress through ${_shortDate(request.observedLast)}. Finished counts use completion dates.',
            style: TextStyle(fontSize: 11, color: colors.secondaryText),
          ),
        ],
        if (month) ...[
          heading('Focus areas'),
          InsightsCategories(categories: report.categories),
          const SizedBox(height: 8),
          const Text(
            'Share of tasks finished in this month.',
            style: TextStyle(fontSize: 11),
          ),
        ],
        heading(
          month
              ? 'Completion trend'
              : line
              ? 'Daily completion'
              : 'Tasks finished this week',
        ),
        if (line && report.planned == 0)
          const Text(
            'Plan tasks on a date to see daily completion percentages.',
          ),
        if (line && report.planned == 0)
          TextButton(
            onPressed: () => showInsightsData(context, report),
            child: const Text('View daily activity'),
          ),
        if (!line || report.planned > 0)
          InsightsChart(
            key: ValueKey(
              'chart-${request.period.name}-${request.range.first}',
            ),
            points: points,
            percent: line,
            onViewData: () => showInsightsData(context, report),
          ),
        if (line)
          const Text(
            'Days without scheduled tasks are left open.',
            style: TextStyle(fontSize: 11),
          ),
        if (month)
          const Text(
            'W1: 1–7 · W2: 8–14 · W3: 15–21 · W4: 22–28 · W5: remaining days',
            style: TextStyle(fontSize: 11),
          ),
        if (month) ...[
          const SizedBox(height: 20),
          InsightsSummary(report: report),
          const SizedBox(height: 10),
          Text(
            'Scheduled progress through ${_shortDate(request.observedLast)}.',
            style: TextStyle(fontSize: 11, color: colors.secondaryText),
          ),
        ],
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colors.accentSurface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    LucideIcons.sparkles,
                    size: 20,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Highlights',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (report.earlyHistory)
                const Text(
                  'A small snapshot so far. More active days in this view will help reveal patterns.',
                ),
              if (busiest.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    busiest.length == 1
                        ? '${_shortDate(busiest.single.date)} was your most active day, with ${_finishedLabel(busiest.single.finished)}.'
                        : '${busiest.length} days shared the highest count: ${_finishedLabel(busiest.first.finished)} each.',
                  ),
                ),
              if (comparison != null) ...[
                Text(
                  comparison.current > comparison.previous
                      ? '${comparison.current - comparison.previous} more ${comparison.current - comparison.previous == 1 ? 'task' : 'tasks'} finished in the matching window.'
                      : '${_finishedLabel(comparison.current)} in this window, compared with ${comparison.previous} previously.',
                ),
                const SizedBox(height: 5),
                Text(
                  '${_rangeText(comparison.currentRange)} vs ${_rangeText(comparison.previousRange)}',
                  style: const TextStyle(fontSize: 11),
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Comparisons use completed days with earlier activity to compare.',
                  ),
                ),
              if (month && top != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    report.categories.length == 1 ||
                            top.count > report.categories[1].count
                        ? '${top.label} has the largest share: ${_finishedLabel(top.count)}.'
                        : 'Your finished tasks span ${report.categories.length} categories.',
                  ),
                ),
              if (report.pending > 0) ...[
                const SizedBox(height: 12),
                Text(
                  '${report.pending} scheduled ${report.pending == 1 ? 'task is' : 'tasks are'} still open in this period. Choose one small next step.',
                ),
                TextButton(
                  onPressed: () => context.go('/calendar'),
                  child: const Text('Open Calendar'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
