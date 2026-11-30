import 'dart:async';

import 'package:dayflow/core/utils/local_date.dart';
import 'package:dayflow/core/utils/reminder_instant.dart';
import 'package:dayflow/database/app_database.dart';
import 'package:dayflow/database/daos/reminder_change_dao.dart';
import 'package:dayflow/database/write_metadata.dart';
import 'package:dayflow/features/reminders/application/reminder_coordinator.dart';
import 'package:dayflow/features/reminders/application/reminder_platform.dart';
import 'package:dayflow/features/settings/application/settings_providers.dart';
import 'package:dayflow/features/settings/data/sqlite_settings_repository.dart';
import 'package:dayflow/features/settings/domain/app_preferences.dart';
import 'package:dayflow/features/tasks/data/sqlite_task_repository.dart';
import 'package:dayflow/features/tasks/domain/task_entity.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_reminders.dart';

void main() {
  test(
    'A transient startup failure can retry and subscribe to subsequent changes',
    () async {
      final changes = StreamController<void>.broadcast();
      final platform = FakeReminders()..failStatus = true;
      final coordinator = ReminderCoordinator(platform, () => changes.stream);
      addTearDown(() async {
        coordinator.dispose();
        await changes.close();
      });
      final states = <ReminderSyncState>[];
      final sub = coordinator.watch().listen(states.add);
      addTearDown(sub.cancel);
      await coordinator.start();
      await Future<void>.delayed(Duration.zero);
      expect(states.last.error, contains('Couldn’t start'));
      platform.failStatus = false;
      await coordinator.refresh();
      final before = platform.syncs.length;
      changes.add(null);
      await Future<void>.delayed(Duration.zero);
      await coordinator.refresh();
      expect(platform.syncs.length, greaterThan(before));
      expect(states.last.error, isNull);
    },
  );
  test('Concurrent preference patches preserve unrelated fields and failures do not poison the queue', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = SqliteSettingsRepository(db, WriteMetadata());
    final actions = SettingsActions(repository);
    await Future.wait([
      actions.update((p) => p.copyWith(themeMode: AppThemePreference.dark)),
      actions.update((p) => p.copyWith(remindersEnabled: true)),
    ]);
    final saved = await repository.read();
    expect(saved.themeMode, AppThemePreference.dark);
    expect(saved.remindersEnabled, isTrue);
    await expectLater(
      actions.update((p) => p.copyWith(companionSize: 1)),
      throwsArgumentError,
    );
    await actions.update(
      (p) => p.copyWith(themeMode: AppThemePreference.system),
    );
    expect((await repository.read()).remindersEnabled, isTrue);
  });
  test('Committed task/settings mutations signal reconciliation; rolled-back task content never becomes visible', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final platform = FakeReminders();
    final events = StreamController<void>.broadcast();
    final observed = <int>[];
    platform.onSync = (force) async {
      observed.add((await db.taskDao.onDate('2026-11-30')).length);
      events.add(null);
      return const ReminderSyncState();
    };
    final coordinator = ReminderCoordinator(
      platform,
      ReminderChangeDao(db).watchChanges,
    );
    addTearDown(() async {
      coordinator.dispose();
      await events.close();
      await db.close();
    });
    Future<void> next(Future<void> Function() mutation) async {
      final event = events.stream.first;
      await mutation();
      await event.timeout(const Duration(seconds: 5));
    }

    final initial = events.stream.first;
    await coordinator.start();
    await initial.timeout(const Duration(seconds: 5));
    final tasks = SqliteTaskRepository(db, WriteMetadata());
    late String id;
    await next(() async {
      id = (await tasks.create(
        TaskInput(
          title: 'Commit',
          scheduledDate: LocalDate(2026, 11, 30),
          reminder: ReminderInstant(DateTime.utc(2027)),
        ),
      )).id;
    });
    expect(observed.last, 1);
    await next(() => tasks.setCompleted(id, true).then((_) {}));
    await next(() => tasks.softDelete(id));
    expect(observed.last, 0);
    await next(() => tasks.restore(id));
    expect(observed.last, 1);
    await next(
      () => SqliteSettingsRepository(
        db,
        WriteMetadata(),
      ).write(const AppPreferences(remindersEnabled: true)).then((_) {}),
    );
    expect(platform.syncs.first, isTrue);
    expect(platform.syncs.skip(1), everyElement(isFalse));
    await expectLater(
      db.transaction(() async {
        await tasks.create(
          TaskInput(title: 'Rollback', scheduledDate: LocalDate(2026, 11, 30)),
        );
        throw StateError('Rollback');
      }),
      throwsStateError,
    );
    await coordinator.refresh();
    expect(observed.last, 1);
  });
  test(
    'Sync failure is visible and retry recovers without discarding saved data',
    () async {
      final changes = StreamController<void>();
      final platform = FakeReminders()..failSync = true;
      final coordinator = ReminderCoordinator(platform, () => changes.stream);
      addTearDown(() async {
        coordinator.dispose();
        await changes.close();
      });
      final states = <ReminderSyncState>[];
      final subscription = coordinator.watch().listen(states.add);
      addTearDown(subscription.cancel);
      await coordinator.start();
      await coordinator.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(states.last.error, contains('Couldn’t refresh'));
      platform.failSync = false;
      await coordinator.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(states.last.error, isNull);
    },
  );
}
