import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/local_date.dart';
import '../../../core/utils/reminder_instant.dart';
import '../../settings/application/settings_providers.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/presentation/date_labels.dart';
import '../application/reminder_platform.dart';
import 'reminder_controls.dart';

class TaskReminderField extends ConsumerStatefulWidget {
  const TaskReminderField({
    super.key,
    required this.value,
    required this.taskDate,
    required this.onChanged,
    this.enabled = true,
  });
  final ReminderInstant? value;
  final LocalDate taskDate;
  final ValueChanged<ReminderInstant?> onChanged;
  final bool enabled;
  @override
  ConsumerState<TaskReminderField> createState() => _TaskReminderFieldState();
}

class _TaskReminderFieldState extends ConsumerState<TaskReminderField> {
  bool _working = false;
  String? _error;
  Future<void> _choose() async {
    if (_working || !widget.enabled) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final now = ref.read(localClockProvider)();
      final original = widget.value?.utc.toLocal();
      final date = await pickTaskDate(
        context,
        original == null ? widget.taskDate : LocalDate.fromDateTime(original),
        helpText: 'Choose a reminder date',
      );
      if (date == null || !mounted) return;
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(
          original ?? now.add(const Duration(hours: 1)),
        ),
        helpText: 'Choose a reminder time',
      );
      if (time == null || !mounted) return;
      final local = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      if (local.year != date.year ||
          local.month != date.month ||
          local.day != date.day ||
          local.hour != time.hour ||
          local.minute != time.minute) {
        setState(
          () => _error = 'That local time is skipped by a clock change. Choose another time.',
        );
        return;
      }
      if (!local.isAfter(ref.read(localClockProvider)())) {
        setState(() => _error = 'Choose a future reminder time.');
        return;
      }
      String? zone;
      try {
        zone = await ref.read(reminderPlatformProvider).timezone();
      } on MissingPluginException {
        zone = null;
      }
      if (mounted) widget.onChanged(ReminderInstant(local, timezone: zone));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Couldn’t set a reminder. Try again.');
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _enable() async {
    if (_working) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final allowed = await enableTaskReminders(context, ref);
      if (mounted && !allowed) {
        setState(
          () => _error = 'Notifications are not enabled. Your reminder time can still be saved.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Couldn’t enable reminders. Try again in Settings.',
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final local = value?.utc.toLocal();
    final preferences = ref.watch(preferencesProvider).asData?.value;
    final allowed = value == null
        ? null
        : ref.watch(notificationAllowedProvider);
    final formatted = local == null
        ? 'None'
        : '${MaterialLocalizations.of(context).formatShortDate(local)} · ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(local), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          key: const ValueKey('task-reminder'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(LucideIcons.bell, size: 22),
          title: const Text('Reminder'),
          subtitle: Text(formatted),
          trailing: const Icon(LucideIcons.chevronRight, size: 20),
          onTap: widget.enabled && !_working ? _choose : null,
        ),
        if (value != null) ...[
          TextButton(
            onPressed: widget.enabled && !_working
                ? () => widget.onChanged(null)
                : null,
            child: const Text('Remove reminder'),
          ),
          if (preferences?.remindersEnabled != true) ...[
            const Text(
              'Task reminders are off. Save a time now, or enable notifications to receive it.',
            ),
            TextButton(
              onPressed: widget.enabled && !_working ? _enable : null,
              child: const Text('Enable reminders'),
            ),
          ] else if (allowed?.hasError == true ||
              allowed?.asData?.value == false)
            const Text(
              'Android notifications are blocked or unavailable. Check Reminders in Settings.',
            ),
          const Text(
            'Android may deliver this reminder late to save battery.',
            style: TextStyle(fontSize: 12),
          ),
        ],
        if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
      ],
    );
  }
}
