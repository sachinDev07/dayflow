import 'package:material_ui/material_ui.dart';

import '../../../core/utils/local_date.dart';
import '../domain/task_entity.dart';
import '../domain/task_repository.dart';
import 'task_editor.dart';

/// Shared task editor and undo feedback for Home and Calendar.
Future<void> editTaskWithFeedback(
  BuildContext context, {
  required TaskRepository repository,
  required ScaffoldMessengerState messenger,
  required LocalDate initialDate,
  TaskEntity? task,
}) async {
  final result = await showTaskEditor(
    context,
    initialDate: initialDate,
    task: task,
  );
  if (!messenger.mounted || result == null || !result.deleted) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: const Text('Task deleted'),
      duration: const Duration(seconds: 8),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => _restore(repository, messenger, result.task.id),
      ),
    ),
  );
}

Future<void> _restore(
  TaskRepository repository,
  ScaffoldMessengerState messenger,
  String id,
) async {
  try {
    await repository.restore(id);
  } catch (_) {
    if (messenger.mounted) {
      showTaskMessage(
        messenger,
        'Couldn’t restore this task. Please try again.',
        retry: () => _restore(repository, messenger, id),
      );
    }
  }
}

void showTaskMessage(
  ScaffoldMessengerState messenger,
  String text, {
  VoidCallback? retry,
}) {
  if (!messenger.mounted) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(text),
      action: retry == null
          ? null
          : SnackBarAction(label: 'Retry', onPressed: retry),
    ),
  );
}
