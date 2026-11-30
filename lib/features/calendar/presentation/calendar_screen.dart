import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/utils/local_date.dart';
import '../../../core/widgets/dayflow_button.dart';
import '../../../core/widgets/dayflow_empty_state.dart';
import '../../../core/widgets/dayflow_quick_add_button.dart';
import '../../../core/widgets/dayflow_task_empty_state.dart';
import '../../../database/database_providers.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/domain/task_entity.dart';
import '../../tasks/presentation/date_labels.dart';
import '../../tasks/presentation/task_interactions.dart';
import '../../tasks/presentation/task_row.dart';
import '../application/calendar_providers.dart';
import '../domain/calendar_month.dart';
import '../domain/calendar_repository.dart';
import 'calendar_grid.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen>
    with WidgetsBindingObserver {
  LocalDate? _selected;
  CalendarMonth? _month;
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final Set<String> _busy = {};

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

  void _select(LocalDate date, LocalDate today) => setState(() {
    _selected = date == today ? null : date;
    _month = date == today ? null : CalendarMonth.fromDate(date);
  });

  Future<void> _edit(LocalDate date, [TaskEntity? task]) =>
      editTaskWithFeedback(
        context,
        repository: ref.read(taskRepositoryProvider),
        messenger: _messengerKey.currentState!,
        initialDate: date,
        task: task,
      );

  Future<void> _toggle(TaskEntity task) async {
    if (_busy.contains(task.id)) return;
    setState(() => _busy.add(task.id));
    try {
      await ref
          .read(taskRepositoryProvider)
          .setCompleted(task.id, !task.isCompleted);
    } catch (_) {
      if (mounted) {
        showTaskMessage(
          _messengerKey.currentState!,
          'Couldn’t update this task. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(task.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = LocalDate.fromDateTime(ref.watch(currentTimeProvider));
    final selected = _selected ?? today;
    final month = _month ?? CalendarMonth.fromDate(today);
    final activity = ref.watch(calendarMonthProvider(month));
    final counts = <LocalDate, CalendarDaySummary>{
      for (final item in activity.asData?.value ?? const <CalendarDaySummary>[])
        item.date: item,
    };
    final tasks = ref.watch(tasksOnDateProvider(selected));
    final categories = ref.watch(activeCategoriesProvider).asData?.value ?? [];
    final colors = DayflowColors.of(context);
    final selectedNotes = counts[selected]?.noteCount ?? 0;
    final countCaption = tasks.hasError
        ? 'Unavailable'
        : tasks.asData == null
        ? 'Loading…'
        : '${tasks.asData!.value.length} ${tasks.asData!.value.length == 1 ? 'task' : 'tasks'}';

    void moveMonth(int delta) {
      final next = month.shift(delta);
      if (next != null) _select(next.dateForDay(selected.day), today);
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ScaffoldMessenger(
          key: _messengerKey,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            resizeToAvoidBottomInset: false,
            body: CustomScrollView(
              key: const PageStorageKey('calendar-scroll'),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Calendar',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ),
                            TextButton(
                              key: const ValueKey('calendar-today'),
                              style: TextButton.styleFrom(
                                backgroundColor: colors.accentSurface,
                                minimumSize: const Size(72, 36),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                              ),
                              onPressed: () => _select(today, today),
                              child: const Text('Today'),
                            ),
                          ],
                        ),
                        Text(
                          'Plan, track and stay consistent.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontSize: 13),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          decoration: BoxDecoration(
                            color: colors.surface.withValues(alpha: .7),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: colors.divider.withValues(alpha: .65),
                            ),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                key: const ValueKey('previous-month'),
                                tooltip: 'Previous month',
                                onPressed: month.shift(-1) == null
                                    ? null
                                    : () => moveMonth(-1),
                                icon: const Icon(
                                  LucideIcons.chevronLeft,
                                  size: 21,
                                ),
                              ),
                              Expanded(
                                child: TextButton.icon(
                                  key: const ValueKey('calendar-month-picker'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: colors.text,
                                  ),
                                  iconAlignment: IconAlignment.end,
                                  icon: const Icon(
                                    LucideIcons.chevronDown,
                                    size: 16,
                                  ),
                                  label: Text(
                                    MaterialLocalizations.of(context)
                                        .formatMonthYear(
                                          DateTime(month.year, month.month),
                                        ),
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontSize: 16),
                                  ),
                                  onPressed: () async {
                                    final date = await pickTaskDate(
                                      context,
                                      selected,
                                      helpText: 'Choose a date',
                                    );
                                    if (date != null && mounted) {
                                      _select(date, today);
                                    }
                                  },
                                ),
                              ),
                              IconButton(
                                key: const ValueKey('next-month'),
                                tooltip: 'Next month',
                                onPressed: month.shift(1) == null
                                    ? null
                                    : () => moveMonth(1),
                                icon: const Icon(
                                  LucideIcons.chevronRight,
                                  size: 21,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (activity.isLoading && !activity.hasValue)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: LinearProgressIndicator(
                              semanticsLabel: 'Loading calendar activity',
                            ),
                          ),
                        if (activity.hasError)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Couldn’t load date indicators.'),
                                TextButton(
                                  onPressed: () => ref.invalidate(
                                    calendarMonthProvider(month),
                                  ),
                                  child: const Text('Retry indicators'),
                                ),
                              ],
                            ),
                          ),
                        CalendarGrid(
                          month: month,
                          selected: selected,
                          today: today,
                          summaries: counts,
                          summariesKnown:
                              activity.hasValue && !activity.hasError,
                          onSelected: (date) => _select(date, today),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Semantics(
                                label:
                                    'Selected date: ${MaterialLocalizations.of(context).formatFullDate(calendarDateTime(selected))}',
                                excludeSemantics: true,
                                child: Text(
                                  dateLabel(context, selected),
                                  key: const ValueKey('calendar-selected-date'),
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              fit: FlexFit.tight,
                              child: Text(
                                countCaption,
                                textAlign: TextAlign.end,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                        if (selectedNotes > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.notebookPen,
                                  size: 14,
                                  color: colors.secondaryText,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '$selectedNotes dated ${selectedNotes == 1 ? 'note' : 'notes'}',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
                ...tasks.when(
                  loading: () => [
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: 'Loading selected-day tasks',
                          ),
                        ),
                      ),
                    ),
                  ],
                  error: (error, stack) => [
                    SliverPadding(
                      padding: const EdgeInsets.all(20),
                      sliver: SliverToBoxAdapter(
                        child: DayflowEmptyState(
                          title: 'Couldn’t load your tasks',
                          description: 'Please try again. Your saved tasks have not been removed.',
                          icon: LucideIcons.cloudOff,
                          action: DayflowButton(
                            label: 'Retry tasks',
                            onPressed: () =>
                                ref.invalidate(tasksOnDateProvider(selected)),
                          ),
                        ),
                      ),
                    ),
                  ],
                  data: (records) => records.isEmpty
                      ? [
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            sliver: SliverToBoxAdapter(
                              child: DayflowTaskEmptyState(
                                isToday: selected == today,
                                showAddAction: false,
                                onAdd: () => _edit(selected),
                              ),
                            ),
                          ),
                        ]
                      : [
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            sliver: SliverList.builder(
                              itemCount: records.length,
                              itemBuilder: (context, index) {
                                final task = records[index];
                                return TaskRow(
                                  key: ValueKey(task.id),
                                  task: task,
                                  category: categories
                                      .where((c) => c.id == task.categoryId)
                                      .firstOrNull,
                                  busy: _busy.contains(task.id),
                                  onToggle: () => _toggle(task),
                                  onEdit: () => _edit(selected, task),
                                );
                              },
                            ),
                          ),
                        ],
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
            floatingActionButton: DayflowQuickAddButton(
              key: const ValueKey('calendar-quick-add'),
              tooltip: 'Add task for selected date',
              onPressed: () => _edit(selected),
            ),
          ),
        ),
      ),
    );
  }
}
