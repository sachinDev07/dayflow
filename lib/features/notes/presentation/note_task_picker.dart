import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/local_date.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/domain/task_entity.dart';
import '../../tasks/presentation/date_labels.dart';

Future<TaskEntity?> pickNoteTask(BuildContext context, LocalDate initialDate) =>
    showModalBottomSheet<TaskEntity>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _TaskPicker(initialDate: initialDate),
    );

class _TaskPicker extends ConsumerStatefulWidget {
  const _TaskPicker({required this.initialDate});
  final LocalDate initialDate;
  @override
  ConsumerState<_TaskPicker> createState() => _TaskPickerState();
}

class _TaskPickerState extends ConsumerState<_TaskPicker> {
  late LocalDate _date = widget.initialDate;
  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksOnDateProvider(_date));
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .75,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Close task picker',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x),
                ),
                Expanded(
                  child: Text(
                    'Link a task',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextButton.icon(
              key: const ValueKey('note-task-date'),
              icon: const Icon(LucideIcons.calendarDays, size: 18),
              label: Text(dateLabel(context, _date)),
              onPressed: () async {
                final date = await pickTaskDate(
                  context,
                  _date,
                  helpText: 'Find tasks on a date',
                );
                if (date != null && mounted) setState(() => _date = date);
              },
            ),
          ),
          Expanded(
            child: tasks.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(tasksOnDateProvider(_date)),
                  child: const Text('Retry tasks'),
                ),
              ),
              data: (records) => records.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No tasks on this date. Choose another date, or close to keep your note independent.',
                      ),
                    )
                  : ListView.builder(
                      itemCount: records.length,
                      itemBuilder: (context, index) {
                        final task = records[index];
                        return ListTile(
                          key: ValueKey('link-task-${task.id}'),
                          title: Text(task.title),
                          leading: Icon(
                            task.isCompleted
                                ? LucideIcons.circleCheck
                                : LucideIcons.circle,
                          ),
                          subtitle: Text(
                            task.isCompleted
                                ? 'Completed task'
                                : 'Pending task',
                          ),
                          onTap: () => Navigator.pop(context, task),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
