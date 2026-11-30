import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/application/settings_providers.dart';
import '../application/reminder_coordinator.dart';
import '../application/reminder_platform.dart';

Future<bool> enableTaskReminders(BuildContext context, WidgetRef ref) async {
  final proceed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Enable task reminders?'),
      content: const Text(
        'DAYFLOW can notify you about the reminders you set. Android may delay delivery to save battery. You can turn reminders off at any time.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Not now'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Continue'),
        ),
      ],
    ),
  );
  if (proceed != true || !context.mounted) return false;
  final granted = await ref.read(reminderPlatformProvider).requestPermission();
  if (!context.mounted) return false;
  ref.invalidate(notificationAllowedProvider);
  if (!granted) return false;
  await ref
      .read(settingsActionsProvider)
      .update((preferences) => preferences.copyWith(remindersEnabled: true));
  await ref.read(reminderCoordinatorProvider).refresh();
  return true;
}
