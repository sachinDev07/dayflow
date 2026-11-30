import 'package:dayflow/app/app.dart';
import 'package:dayflow/app/router/app_router.dart';
import 'package:dayflow/core/utils/local_date.dart';
import 'package:dayflow/database/app_database.dart';
import 'package:dayflow/database/daos/calendar_dao.dart';
import 'package:dayflow/database/database_providers.dart';
import 'package:dayflow/database/write_metadata.dart';
import 'package:dayflow/features/calendar/application/calendar_providers.dart';
import 'package:dayflow/features/calendar/data/sqlite_calendar_repository.dart';
import 'package:dayflow/features/calendar/domain/calendar_month.dart';
import 'package:dayflow/features/calendar/presentation/calendar_grid.dart';
import 'package:dayflow/features/notes/data/sqlite_note_repository.dart';
import 'package:dayflow/features/notes/domain/note_entity.dart';
import 'package:dayflow/features/settings/data/sqlite_category_repository.dart';
import 'package:dayflow/features/settings/domain/category_entity.dart';
import 'package:dayflow/features/tasks/application/task_providers.dart';
import 'package:dayflow/features/tasks/data/sqlite_task_repository.dart';
import 'package:dayflow/features/tasks/domain/task_entity.dart';
import 'package:dayflow/features/tasks/presentation/task_editor.dart';
import 'package:dayflow/features/tasks/presentation/task_row.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/ui_review.dart';

void main() {
  initializeUiReview();
  setUpAll(loadUiReviewFonts);
  final today = LocalDate(2026, 11, 26);
  late AppDatabase db;
  late SqliteTaskRepository tasks;
  late SqliteNoteRepository notes;
  late ProviderContainer container;
  late DateTime now;
  bool failIndicators = false;
  bool failTasks = false;
  final boundary = GlobalKey();

  setUp(() {
    now = DateTime(2026, 11, 26, 10);
    failIndicators = false;
    failTasks = false;
    db = AppDatabase(NativeDatabase.memory());
    final metadata = WriteMetadata();
    tasks = SqliteTaskRepository(db, metadata);
    notes = SqliteNoteRepository(db, metadata);
    final calendar = SqliteCalendarRepository(CalendarDao(db));
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        taskRepositoryProvider.overrideWithValue(tasks),
        currentTimeProvider.overrideWith((ref) => now),
        calendarMonthProvider.overrideWith(
          (ref, month) => failIndicators
              ? Stream.error(StateError('Injected indicator failure'))
              : calendar.watchMonth(month),
        ),
        tasksOnDateProvider.overrideWith(
          (ref, date) => failTasks
              ? Stream.error(StateError('Injected task failure'))
              : tasks.watchDate(date),
        ),
      ],
    );
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> launch(
    WidgetTester tester, {
    ThemeMode theme = ThemeMode.light,
    Size size = const Size(390, 900),
    double scale = 1,
  }) async {
    configureReviewViewport(tester, size: size, scale: scale);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: UncontrolledProviderScope(
          container: container,
          child: DayflowApp(themeMode: theme),
        ),
      ),
    );
    await tester.pumpAndSettle();
    container.read(appRouterProvider).go('/calendar');
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        150,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
    }
    await Scrollable.ensureVisible(
      tester.element(finder),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Selected Calendar date is passed to Quick Add and shares saved tasks with Home',
    (tester) async {
      await launch(tester);
      final tomorrow = today.addDays(1);
      await tap(tester, find.byKey(ValueKey('calendar-day-$tomorrow')));
      await tester.tap(find.byKey(const ValueKey('calendar-quick-add')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TaskEditor>(find.byType(TaskEditor)).initialDate,
        tomorrow,
      );
      await tester.enterText(
        find.byType(TextFormField).first,
        'Plan from Calendar',
      );
      await tester.pump();
      await tester.tap(find.text('Save Task'));
      await tester.pumpAndSettle();
      expect((await tasks.onDate(tomorrow)).single.title, 'Plan from Calendar');
      expect(await tasks.onDate(today), isEmpty);
      expect(find.byKey(ValueKey('task-marker-$tomorrow')), findsOneWidget);
      expect(find.text('Plan from Calendar'), findsOneWidget);
      container.read(appRouterProvider).go('/home');
      await tester.pumpAndSettle();
      expect(find.text('Plan from Calendar'), findsNothing);
      await tap(tester, find.byKey(ValueKey('day-$tomorrow')));
      expect(find.text('Plan from Calendar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Calendar completes, reopens, moves, deletes and undoes a task without copying its ID',
    (tester) async {
      final task = await tasks.create(
        TaskInput(title: 'Calendar task', scheduledDate: today),
      );
      await launch(tester);
      await tap(tester, find.byKey(ValueKey('toggle-${task.id}')));
      expect((await tasks.get(task.id))!.isCompleted, isTrue);
      expect(find.byKey(ValueKey('task-marker-$today')), findsOneWidget);
      await tap(tester, find.byKey(ValueKey('toggle-${task.id}')));
      expect((await tasks.get(task.id))!.completedAt, isNull);
      await tap(tester, find.byKey(ValueKey('edit-${task.id}')));
      await tap(tester, find.byKey(const ValueKey('task-date-Tomorrow')));
      await tester.tap(find.text('Update Task'));
      await tester.pumpAndSettle();
      final tomorrow = today.addDays(1);
      expect((await tasks.get(task.id))!.scheduledDate, tomorrow);
      expect(find.byKey(ValueKey('task-marker-$today')), findsNothing);
      await tap(tester, find.byKey(ValueKey('calendar-day-$tomorrow')));
      await tap(tester, find.byKey(ValueKey('edit-${task.id}')));
      await tester.tap(find.byTooltip('Delete task'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete task').last);
      await tester.pumpAndSettle();
      expect(await tasks.get(task.id), isNull);
      expect(find.byKey(ValueKey('task-marker-$tomorrow')), findsNothing);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect((await tasks.get(task.id))!.id, task.id);
      expect(find.byKey(ValueKey('task-marker-$tomorrow')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Month navigation clamps dates, Today resets, and date picker jumps across years',
    (tester) async {
      now = DateTime(2026, 1, 31, 10);
      await launch(tester);
      await tester.tap(find.byKey(const ValueKey('next-month')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CalendarGrid>(find.byType(CalendarGrid)).selected,
        LocalDate(2026, 2, 28),
      );
      await tester.tap(find.byKey(const ValueKey('previous-month')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CalendarGrid>(find.byType(CalendarGrid)).selected,
        LocalDate(2026, 1, 28),
      );
      await tester.tap(find.byKey(const ValueKey('calendar-today')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CalendarGrid>(find.byType(CalendarGrid)).selected,
        LocalDate(2026, 1, 31),
      );
      await tester.tap(find.byKey(const ValueKey('calendar-month-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Switch to input'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '12/31/2027');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CalendarGrid>(find.byType(CalendarGrid)).selected,
        LocalDate(2027, 12, 31),
      );
      await tester.tap(find.byKey(const ValueKey('calendar-quick-add')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TaskEditor>(find.byType(TaskEditor)).initialDate,
        LocalDate(2027, 12, 31),
      );
      await tester.enterText(
        find.byType(TextFormField).first,
        'A future Calendar task',
      );
      await tester.pump();
      await tester.tap(find.text('Save Task'));
      await tester.pumpAndSettle();
      expect(
        (await tasks.onDate(LocalDate(2027, 12, 31))).single.title,
        'A future Calendar task',
      );
    },
  );

  testWidgets(
    'Actual note and task markers are distinct; undated/deleted notes stay off the grid',
    (tester) async {
      await tasks.create(TaskInput(title: 'One task', scheduledDate: today));
      await notes.create(NoteInput(content: 'One', date: today));
      final note = await notes.create(NoteInput(content: 'Two', date: today));
      await notes.create(const NoteInput(content: 'Undated'));
      final deleted = await notes.create(
        NoteInput(content: 'Deleted', date: today.addDays(1)),
      );
      await notes.softDelete(deleted.id);
      await launch(tester);
      expect(find.byKey(ValueKey('task-marker-$today')), findsOneWidget);
      expect(
        tester
            .widget<CalendarMarker>(find.byKey(ValueKey('note-marker-$today')))
            .note,
        isTrue,
      );
      expect(
        find.byKey(ValueKey('note-marker-${today.addDays(1)}')),
        findsNothing,
      );
      expect(find.text('2 dated notes'), findsOneWidget);
      await notes.update(
        note.id,
        NoteInput(content: 'Moved', date: today.addDays(1)),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 dated note'), findsOneWidget);
      expect(
        find.byKey(ValueKey('note-marker-${today.addDays(1)}')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Adjacent cells change month and date bounds disable impossible navigation',
    (tester) async {
      now = DateTime(1, 1, 1, 10);
      await launch(tester);
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('previous-month')))
            .onPressed,
        isNull,
      );
      await tap(
        tester,
        find.byKey(ValueKey('calendar-day-${LocalDate(1, 2, 1)}')),
      );
      expect(
        tester.widget<CalendarGrid>(find.byType(CalendarGrid)).month,
        CalendarMonth(1, 2),
      );
      now = DateTime(9999, 12, 31, 10);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const ValueKey('calendar-today')));
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('next-month')))
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Independent read errors retry without hiding date navigation or saved tasks',
    (tester) async {
      await tasks.create(
        TaskInput(title: 'Saved before error', scheduledDate: today),
      );
      failIndicators = true;
      failTasks = true;
      await launch(tester);
      expect(find.text('Couldn’t load date indicators.'), findsOneWidget);
      expect(find.text('Couldn’t load your tasks'), findsOneWidget);
      failIndicators = false;
      failTasks = false;
      await tap(tester, find.text('Retry indicators'));
      await tap(tester, find.text('Retry tasks'));
      expect(find.text('Saved before error'), findsOneWidget);
      expect(find.byKey(ValueKey('task-marker-$today')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Following Today refreshes across month boundaries, explicit dates stay selected',
    (tester) async {
      now = DateTime(2026, 12, 31, 23, 59);
      await launch(tester);
      now = DateTime(2027, 1, 1, 0, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(
        tester.widget<CalendarGrid>(find.byType(CalendarGrid)).month,
        CalendarMonth(2027, 1),
      );
      await tap(
        tester,
        find.byKey(ValueKey('calendar-day-${LocalDate(2027, 1, 2)}')),
      );
      now = DateTime(2027, 2, 1, 10);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(
        tester.widget<CalendarGrid>(find.byType(CalendarGrid)).selected,
        LocalDate(2027, 1, 2),
      );
    },
  );

  testWidgets(
    'Calendar preview matches the approved light layout with actual task/note fixtures',
    (tester) async {
      now = DateTime(2026, 1, 28, 10);
      final date = LocalDate.fromDateTime(now);
      final work = await SqliteCategoryRepository(
        db,
        WriteMetadata(),
      ).create(const CategoryInput(name: 'Work', color: 0x7FB7FF));
      await tasks.create(
        TaskInput(
          title: 'Finish project proposal',
          scheduledDate: date,
          priority: TaskPriority.high,
        ),
      );
      await tasks.create(
        TaskInput(
          title: 'Team standup meeting',
          scheduledDate: date,
          categoryId: work.id,
        ),
      );
      await tasks.create(
        TaskInput(title: 'Buy groceries', scheduledDate: date),
      );
      await notes.create(
        NoteInput(content: 'Planning notes', date: date.addDays(-2)),
      );
      await tasks.create(
        TaskInput(
          title: 'A task on another day',
          scheduledDate: date.addDays(-5),
        ),
      );
      await launch(tester);
      expect(find.text('3 tasks'), findsOneWidget);
      expect(find.text('January 2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await exportUiReview(tester, boundary, 'calendar-light');
    },
  );

  testWidgets(
    'Empty and dark Calendar layouts keep the same theme and Quick Add',
    (tester) async {
      await launch(tester, theme: ThemeMode.dark);
      expect(find.byKey(const ValueKey('calendar-quick-add')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await exportUiReview(tester, boundary, 'calendar-dark-empty');
    },
  );

  testWidgets(
    'Small screen and 200% text keep grid dates, markers and task actions usable',
    (tester) async {
      await tasks.create(
        TaskInput(title: 'A readable Calendar task', scheduledDate: today),
      );
      await launch(tester, size: const Size(320, 568), scale: 2);
      expect(tester.takeException(), isNull);
      await exportUiReview(tester, boundary, 'calendar-large-text');
      await tester.tap(find.byKey(const ValueKey('calendar-quick-add')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TaskEditor>(find.byType(TaskEditor)).initialDate,
        today,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Selected-day list renders lazily with 110 tasks', (
    tester,
  ) async {
    for (var i = 0; i < 110; i++) {
      await tasks.create(
        TaskInput(title: 'Calendar item $i', scheduledDate: today),
      );
    }
    await launch(tester);
    expect(find.byType(TaskRow).evaluate().length, lessThan(30));
    await tester.scrollUntilVisible(
      find.text('Calendar item 109'),
      500,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 40,
    );
    expect(find.text('Calendar item 109'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
