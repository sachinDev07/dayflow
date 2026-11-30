import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/utils/local_date.dart';
import '../../../core/widgets/dayflow_button.dart';
import '../../../core/widgets/dayflow_empty_state.dart';
import '../../../database/database_providers.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/domain/daily_tasks.dart';
import '../../tasks/domain/task_entity.dart';
import '../../tasks/presentation/task_interactions.dart';
import '../../tasks/presentation/task_row.dart';
import '../../../app/theme/design_tokens.dart';
import 'daily_progress.dart';
import 'home_date_selector.dart';
import '../../../core/widgets/dayflow_task_empty_state.dart';
import '../../../core/widgets/dayflow_quick_add_button.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  // Null follows the current day across midnight and foreground resumes.
  LocalDate? _selected;
  bool _showCompleted = true;
  final Set<String> _busy = {};
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final _tasksHeadingKey = GlobalKey();

  void _viewTasks() {
    setState(() => _showCompleted = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final heading = _tasksHeadingKey.currentContext;
      if (mounted && heading != null) {
        Scrollable.ensureVisible(
          heading,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : DayflowMotion.interaction,
        );
      }
    });
  }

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

  Future<void> _edit(LocalDate date, [TaskEntity? task]) =>
      editTaskWithFeedback(
        context,
        repository: ref.read(taskRepositoryProvider),
        messenger: _messengerKey.currentState!,
        initialDate: date,
        task: task,
      );

  void _message(String text) =>
      showTaskMessage(_messengerKey.currentState!, text);

  Future<void> _toggle(TaskEntity task) async {
    if (_busy.contains(task.id)) return;
    setState(() => _busy.add(task.id));
    try {
      await ref
          .read(taskRepositoryProvider)
          .setCompleted(task.id, !task.isCompleted);
    } catch (_) {
      if (mounted) _message('Couldn’t update this task. Please try again.');
    } finally {
      if (mounted) setState(() => _busy.remove(task.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(currentTimeProvider);
    final today = LocalDate.fromDateTime(now);
    final date = _selected ?? today;
    final tasks = ref.watch(tasksOnDateProvider(date));
    final categories = ref.watch(activeCategoriesProvider).asData?.value ?? [];
    final hour = now.hour;
    final greeting = hour < 12
        ? 'Good Morning'
        : hour < 17
        ? 'Good Afternoon'
        : 'Good Evening';
    final colors = DayflowColors.of(context);
    final empty = tasks.asData?.value.isEmpty ?? false;
    final roomyEmptyState =
        MediaQuery.sizeOf(context).height >= 700 &&
        MediaQuery.textScalerOf(context).scale(14) <= 21;

    Widget row(TaskEntity task) => TaskRow(
      key: ValueKey(task.id),
      task: task,
      busy: _busy.contains(task.id),
      category: categories.where((c) => c.id == task.categoryId).firstOrNull,
      onToggle: () => _toggle(task),
      onEdit: () => _edit(date, task),
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ScaffoldMessenger(
          key: _messengerKey,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            resizeToAvoidBottomInset: false,
            body: CustomScrollView(
              key: const PageStorageKey('home-scroll'),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            Text(
                              greeting,
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const Text(
                              '👋',
                              style: TextStyle(
                                fontSize: 23,
                                fontFamilyFallback: [
                                  'Segoe UI Emoji',
                                  'Noto Color Emoji',
                                  'Apple Color Emoji',
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Let’s make today productive.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontSize: 13),
                        ),
                        const SizedBox(height: 10),
                        HomeDateSelector(
                          selected: date,
                          today: today,
                          onSelected: (value) {
                            setState(() {
                              _selected = value == today ? null : value;
                              _showCompleted = true;
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
                ...tasks.when(
                  loading: () => [
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: 'Loading tasks',
                          ),
                        ),
                      ),
                    ),
                  ],
                  error: (error, stack) => [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: DayflowEmptyState(
                          title: 'Couldn’t load your tasks',
                          description: 'Please try again. Your saved tasks have not been removed.',
                          icon: LucideIcons.cloudOff,
                          action: DayflowButton(
                            label: 'Retry',
                            onPressed: () =>
                                ref.invalidate(tasksOnDateProvider(date)),
                          ),
                        ),
                      ),
                    ),
                  ],
                  data: (records) {
                    final day = DailyTasks(date, records);
                    return <Widget>[
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        sliver: SliverToBoxAdapter(
                          child: DailyProgress(
                            tasks: day,
                            isToday: date == today,
                            onViewTasks: _viewTasks,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 6, 12, 0),
                        sliver: SliverToBoxAdapter(
                          child: Row(
                            key: _tasksHeadingKey,
                            children: [
                              Expanded(
                                child: Text(
                                  '${date == today ? 'Today’s' : 'Daily'} tasks (${day.pending.length})',
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontSize: 18),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Add task',
                                onPressed: () => _edit(date),
                                icon: Icon(
                                  LucideIcons.plus,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                style: IconButton.styleFrom(
                                  backgroundColor: colors.accentSurface,
                                  fixedSize: const Size(34, 34),
                                  visualDensity: VisualDensity.compact,
                                  tapTargetSize: MaterialTapTargetSize.padded,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (day.total == 0)
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverToBoxAdapter(
                            child: DayflowTaskEmptyState(
                              showAddAction: roomyEmptyState,
                              isToday: date == today,
                              onAdd: () => _edit(date),
                            ),
                          ),
                        ),
                      if (day.total > 0 && day.pending.isEmpty)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            child: Text(
                              'All tasks complete. Make room for a little breathing space.',
                            ),
                          ),
                        ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        sliver: SliverList.builder(
                          itemCount: day.pending.length,
                          itemBuilder: (context, index) =>
                              row(day.pending[index]),
                        ),
                      ),
                      if (day.completed.isNotEmpty) ...[
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverToBoxAdapter(
                            child: Semantics(
                              expanded: _showCompleted,
                              child: ListTile(
                                minTileHeight: 48,
                                contentPadding: EdgeInsets.zero,
                                key: const ValueKey('completed-section'),
                                title: Text(
                                  'Completed (${day.completed.length})',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                trailing: Icon(
                                  _showCompleted
                                      ? LucideIcons.chevronUp
                                      : LucideIcons.chevronDown,
                                ),
                                onTap: () => setState(
                                  () => _showCompleted = !_showCompleted,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_showCompleted)
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            sliver: SliverList.builder(
                              itemCount: day.completed.length,
                              itemBuilder: (context, index) =>
                                  row(day.completed[index]),
                            ),
                          ),
                      ],
                    ];
                  },
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
            floatingActionButton: empty && roomyEmptyState
                ? null
                : DayflowQuickAddButton(
                    key: const ValueKey('quick-add'),
                    onPressed: () => _edit(date),
                  ),
          ),
        ),
      ),
    );
  }
}
