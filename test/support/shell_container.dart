import 'package:dayflow/features/tasks/application/task_providers.dart';
import 'package:dayflow/features/calendar/application/calendar_providers.dart';
import 'package:dayflow/features/notes/application/note_providers.dart';
import 'package:dayflow/features/settings/application/settings_providers.dart';
import 'package:dayflow/features/settings/domain/app_preferences.dart';
import 'package:dayflow/features/reminders/application/reminder_coordinator.dart';
import 'package:dayflow/features/reminders/application/reminder_platform.dart';
import 'package:dayflow/features/insights/application/insights_providers.dart';
import 'package:dayflow/features/insights/domain/insights_report.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Shell/design tests don't need platform plugins or a database connection.
ProviderContainer shellContainer() {
  final container = ProviderContainer(
    overrides: [
      preferencesProvider.overrideWith(
        (ref) => Stream.value(const AppPreferences()),
      ),
      reminderRuntimeProvider.overrideWith((ref) {}),
      reminderSyncProvider.overrideWith(
        (ref) => Stream.value(const ReminderSyncState()),
      ),
      currentTimeProvider.overrideWithValue(DateTime(2026, 11, 18, 10)),
      tasksOnDateProvider.overrideWith((ref, date) => Stream.value([])),
      activeCategoriesProvider.overrideWith((ref) => Stream.value([])),
      calendarMonthProvider.overrideWith((ref, month) => Stream.value([])),
      notesProvider.overrideWith((ref) => Stream.value([])),
      insightsProvider.overrideWith(
        (ref, request) => Stream.value(
          InsightsReport(
            request: request,
            days: const [],
            categories: const [],
          ),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}
