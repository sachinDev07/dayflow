import 'package:dayflow/app/app.dart';
import 'package:dayflow/app/router/app_router.dart';
import 'package:dayflow/core/utils/local_date.dart';
import 'package:dayflow/core/utils/reminder_instant.dart';
import 'package:dayflow/database/app_database.dart';
import 'package:dayflow/database/database_providers.dart';
import 'package:dayflow/database/write_metadata.dart';
import 'package:dayflow/features/notes/domain/note_entity.dart';
import 'package:dayflow/features/reminders/application/reminder_coordinator.dart';
import 'package:dayflow/features/reminders/application/reminder_platform.dart';
import 'package:dayflow/features/settings/data/sqlite_settings_repository.dart';
import 'package:dayflow/features/settings/domain/app_preferences.dart';
import 'package:dayflow/features/settings/domain/settings_repository.dart';
import 'package:dayflow/features/tasks/application/task_providers.dart';
import 'package:dayflow/features/tasks/domain/task_entity.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_reminders.dart';
import '../support/ui_review.dart';

class ControlledSettings implements SettingsRepository {
  ControlledSettings(this.delegate);
  final SettingsRepository delegate;
  bool fail = false;
  @override
  Future<AppPreferences> read() => delegate.read();
  @override
  Stream<AppPreferences> watch() => delegate.watch();
  @override
  Future<AppPreferences> write(AppPreferences preferences) {
    if (fail) throw StateError('Injected preference write failure');
    return delegate.write(preferences);
  }
}

void main() {
  initializeUiReview();
  setUpAll(loadUiReviewFonts);
  late AppDatabase db;
  late ProviderContainer container;
  late ControlledSettings settings;
  late FakeReminders platform;
  final now = DateTime(2026, 11, 30, 10);
  final today = LocalDate(2026, 11, 30);
  final boundary = GlobalKey();
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = ControlledSettings(
      SqliteSettingsRepository(db, WriteMetadata()),
    );
    platform = FakeReminders();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        settingsRepositoryProvider.overrideWithValue(settings),
        reminderPlatformProvider.overrideWithValue(platform),
        reminderRuntimeProvider.overrideWith((ref) {}),
        currentTimeProvider.overrideWith((ref) => now),
        localClockProvider.overrideWithValue(() => now),
      ],
    );
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });
  Future<void> launch(
    WidgetTester tester, {
    Size size = const Size(390, 900),
    double scale = 1,
  }) async {
    configureReviewViewport(tester, size: size, scale: scale);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: UncontrolledProviderScope(
          container: container,
          child: const DayflowApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    container.read(appRouterProvider).go('/settings');
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        180,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Saved light/dark/system preferences apply to the whole app and Back returns to Settings',
    (tester) async {
      await launch(tester);
      expect(platform.requests, 0);
      await tap(tester, find.text('Appearance'));
      await tap(tester, find.byKey(const ValueKey('theme-dark')));
      expect((await settings.read()).themeMode, AppThemePreference.dark);
      expect(
        Theme.of(tester.element(find.text('Dark'))).brightness,
        Brightness.dark,
      );
      await tap(tester, find.byKey(const ValueKey('theme-system')));
      expect((await settings.read()).themeMode, AppThemePreference.system);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Light'))).brightness,
        Brightness.light,
      );
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Light'))).brightness,
        Brightness.dark,
      );
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        '/settings',
      );
      expect(find.text('Appearance'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Let’s make today productive.'), findsOneWidget);
      await tap(tester, find.byTooltip('Reminder settings'));
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        '/settings/reminders',
      );
      expect(find.text('Task reminders'), findsOneWidget);
      expect(platform.requests, 0);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);
      container.read(appRouterProvider).go('/settings/about');
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        '/settings',
      );
    },
  );
  testWidgets(
    'Failed appearance saves preserve the previous theme and retry succeeds',
    (tester) async {
      await launch(tester);
      await tap(tester, find.text('Appearance'));
      settings.fail = true;
      await tap(tester, find.byKey(const ValueKey('theme-dark')));
      expect((await settings.read()).themeMode, AppThemePreference.light);
      expect(
        find.textContaining('Couldn’t save your appearance'),
        findsOneWidget,
      );
      settings.fail = false;
      await tap(tester, find.byKey(const ValueKey('theme-dark')));
      expect((await settings.read()).themeMode, AppThemePreference.dark);
    },
  );
  testWidgets(
    'Reminder permission is explicit; denial does not enable scheduling and retry/disable persist',
    (tester) async {
      await launch(tester);
      await tap(tester, find.text('Reminders'));
      expect(platform.requests, 0);
      await tap(tester, find.byKey(const ValueKey('reminders-enabled')));
      await tap(tester, find.text('Not now'));
      expect(platform.requests, 0);
      await tap(tester, find.byKey(const ValueKey('reminders-enabled')));
      await tap(tester, find.text('Continue'));
      expect(platform.requests, 1);
      expect((await settings.read()).remindersEnabled, isFalse);
      await tap(tester, find.text('Open Android notification settings'));
      expect(platform.settingsOpens, 1);
      platform.granted = true;
      await tap(tester, find.byKey(const ValueKey('reminders-enabled')));
      await tap(tester, find.text('Continue'));
      expect((await settings.read()).remindersEnabled, isTrue);
      platform.granted = false;
      container.invalidate(notificationAllowedProvider);
      await tester.pumpAndSettle();
      expect(find.text('Android notifications are blocked.'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('reminders-enabled')));
      expect((await settings.read()).remindersEnabled, isFalse);
    },
  );
  testWidgets(
    'Category creation, editing, archive and Undo preserve linked task/note identities',
    (tester) async {
      await launch(tester);
      await tap(tester, find.text('Categories'));
      await tap(tester, find.text('New category'));
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Save category'),
            )
            .onPressed,
        isNull,
      );
      await tester.enterText(
        find.byKey(const ValueKey('category-name')),
        'Work',
      );
      await tap(tester, find.byKey(ValueKey('category-color-${0x438BE3}')));
      await tap(tester, find.text('Save category'));
      final repository = container.read(categoryRepositoryProvider);
      final category = (await repository.all()).single;
      expect(category.color, 0x438BE3);
      final task = await container
          .read(taskRepositoryProvider)
          .create(
            TaskInput(
              title: 'Linked task',
              scheduledDate: today,
              categoryId: category.id,
            ),
          );
      final note = await container
          .read(noteRepositoryProvider)
          .create(NoteInput(content: 'Linked note', categoryId: category.id));
      await tap(tester, find.byKey(ValueKey('category-row-${category.id}')));
      await tester.enterText(
        find.byKey(const ValueKey('category-name')),
        'Work plans',
      );
      await tap(tester, find.text('Save category'));
      expect((await repository.all()).single.id, category.id);
      await tap(tester, find.byTooltip('Archive Work plans'));
      await tap(tester, find.text('Archive category').last);
      expect(await repository.all(), isEmpty);
      expect(
        (await container.read(taskRepositoryProvider).get(task.id))!.categoryId,
        category.id,
      );
      expect(
        (await container.read(noteRepositoryProvider).get(note.id))!.categoryId,
        category.id,
      );
      await tap(tester, find.text('Undo'));
      expect((await repository.all()).single.name, 'Work plans');
    },
  );
  testWidgets(
    'Task reminder can be saved while alerts are off, survives moving the task and can be removed',
    (tester) async {
      await launch(tester);
      container.read(appRouterProvider).go('/home');
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const ValueKey('quick-add')));
      await tester.enterText(find.byType(TextFormField).first, 'Reminder task');
      await tap(tester, find.text('More options'));
      await tap(tester, find.byKey(const ValueKey('task-reminder')));
      await tap(tester, find.text('OK').last);
      await tap(tester, find.text('OK').last);
      expect(find.textContaining('Task reminders are off'), findsOneWidget);
      await tap(tester, find.text('Save Task'));
      final repository = container.read(taskRepositoryProvider);
      final task = (await repository.onDate(today)).single;
      expect(task.reminder!.utc, DateTime(2026, 11, 30, 11).toUtc());
      expect(task.reminder!.timezone, 'Asia/Kolkata');
      expect(platform.requests, 0);
      await tap(tester, find.byKey(ValueKey('edit-${task.id}')));
      await tap(tester, find.text('Tomorrow'));
      await tap(tester, find.text('Update Task'));
      expect(
        (await repository.get(task.id))!.reminder!.epochMilliseconds,
        task.reminder!.epochMilliseconds,
      );
      await tap(tester, find.byKey(ValueKey('day-${today.addDays(1)}')));
      await tap(tester, find.byKey(ValueKey('edit-${task.id}')));
      await tap(tester, find.text('Remove reminder'));
      await tap(tester, find.text('Update Task'));
      expect((await repository.get(task.id))!.reminder, isNull);
    },
  );
  testWidgets(
    'Expanded reminder controls and Save remain reachable with a keyboard at 200% text',
    (tester) async {
      await settings.write(
        const AppPreferences(themeMode: AppThemePreference.dark),
      );
      final repository = container.read(taskRepositoryProvider);
      final task = await repository.create(
        TaskInput(
          title: 'Accessible reminder',
          scheduledDate: today,
          reminder: ReminderInstant(
            DateTime(2026, 11, 30, 11),
            timezone: 'Asia/Kolkata',
          ),
        ),
      );
      await launch(tester, size: const Size(320, 568), scale: 2);
      container.read(appRouterProvider).go('/home');
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(ValueKey('edit-${task.id}')));
      tester.view.viewInsets = const FakeViewPadding(bottom: 190);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Remove reminder'));
      await tap(tester, find.text('Update Task'));
      expect((await repository.get(task.id))!.reminder, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Settings screens use the approved palette and remain usable at 200% text',
    (tester) async {
      await launch(tester);
      await exportUiReview(tester, boundary, 'settings-light');
      await tap(tester, find.text('Appearance'));
      await exportUiReview(tester, boundary, 'appearance-light');
      await tap(tester, find.byKey(const ValueKey('theme-dark')));
      await exportUiReview(tester, boundary, 'appearance-dark');
      expect(tester.takeException(), isNull);
      for (final route in [
        '/settings',
        '/settings/appearance',
        '/settings/reminders',
        '/settings/categories',
        '/settings/privacy',
        '/settings/about',
      ]) {
        tester.view.physicalSize = const Size(320, 568);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        container.read(appRouterProvider).go(route);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: route);
      }
    },
  );
}
