import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/application/settings_providers.dart';
import '../../settings/presentation/settings_page.dart';
import '../application/reminder_coordinator.dart';
import '../application/reminder_platform.dart';
import 'reminder_controls.dart';

class ReminderSettingsScreen extends ConsumerStatefulWidget {
  const ReminderSettingsScreen({super.key});
  @override
  ConsumerState<ReminderSettingsScreen> createState() =>
      _ReminderSettingsScreenState();
}

class _ReminderSettingsScreenState
    extends ConsumerState<ReminderSettingsScreen> {
  bool _busy = false;
  String? _message;
  Future<void> _set(bool enabled) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (enabled) {
        final allowed = await enableTaskReminders(context, ref);
        if (mounted && !allowed) {
          setState(
            () => _message = 'Reminders remain off. You can allow notifications in Android settings.',
          );
        }
      } else {
        await ref
            .read(settingsActionsProvider)
            .update(
              (preferences) => preferences.copyWith(remindersEnabled: false),
            );
        await ref.read(reminderCoordinatorProvider).refresh();
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Couldn’t change reminders. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(preferencesProvider);
    final allowed = ref.watch(notificationAllowedProvider);
    final sync = ref.watch(reminderSyncProvider).asData?.value;
    return SettingsPage(
      title: 'Reminders',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('A gentle nudge for the tasks you choose.'),
          const SizedBox(height: 20),
          if (preferences.asData != null)
            SwitchListTile(
              key: const ValueKey('reminders-enabled'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Task reminders'),
              subtitle: const Text('Use the times saved on your tasks.'),
              value: preferences.asData!.value.remindersEnabled,
              onChanged: _busy ? null : _set,
            )
          else if (preferences.hasError)
            TextButton(
              onPressed: () => ref.invalidate(preferencesProvider),
              child: const Text('Retry preferences'),
            )
          else
            const LinearProgressIndicator(),
          const SizedBox(height: 12),
          Text(
            allowed.isLoading
                ? 'Checking Android notifications…'
                : allowed.hasError
                ? 'Couldn’t check Android notifications.'
                : allowed.asData!.value
                ? 'Android notifications are allowed.'
                : 'Android notifications are blocked.',
          ),
          if (allowed.hasError)
            TextButton(
              onPressed: () => ref.invalidate(notificationAllowedProvider),
              child: const Text('Retry permission status'),
            ),
          TextButton(
            onPressed: _busy
                ? null
                : () async {
                    try {
                      await ref.read(reminderPlatformProvider).openSettings();
                    } catch (_) {
                      if (mounted) {
                        setState(
                          () => _message =
                              'Couldn’t open Android settings. Try again.',
                        );
                      }
                    }
                  },
            child: const Text('Open Android notification settings'),
          ),
          if (_message != null)
            Semantics(liveRegion: true, child: Text(_message!)),
          if (sync?.error != null) ...[
            Text(sync!.error!),
            TextButton(
              onPressed: () => ref.read(reminderCoordinatorProvider).refresh(),
              child: const Text('Retry reminders'),
            ),
          ] else if (sync != null && sync.enabled && sync.allowed)
            Text(
              '${sync.scheduled} upcoming ${sync.scheduled == 1 ? 'reminder' : 'reminders'} registered.',
            ),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 16),
          Text(
            'Timing and travel',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'Reminders arrive at or after the time you choose. Android may delay them to save battery, sometimes by an hour or more. They are not exact alarms.',
          ),
          const SizedBox(height: 14),
          const Text(
            'A reminder keeps the same moment when you travel; its displayed local time may change. Moving a task to another day keeps its reminder until you change it.',
          ),
          const SizedBox(height: 14),
          const Text(
            'Completing or deleting a task cancels its reminder. Reopening or undoing deletion restores a future reminder. Future reminders are restored after a supported device restart. Force-stopping DAYFLOW prevents reminders until you open it again; past times are not replayed.',
          ),
        ],
      ),
    );
  }
}
