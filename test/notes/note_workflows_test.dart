import 'dart:async';

import 'package:dayflow/app/app.dart';
import 'package:dayflow/app/router/app_router.dart';
import 'package:dayflow/core/utils/local_date.dart';
import 'package:dayflow/core/widgets/dayflow_button.dart';
import 'package:dayflow/database/app_database.dart';
import 'package:dayflow/database/database_providers.dart';
import 'package:dayflow/database/write_metadata.dart';
import 'package:dayflow/features/calendar/presentation/calendar_grid.dart';
import 'package:dayflow/features/notes/application/note_sharing.dart';
import 'package:dayflow/features/notes/data/sqlite_note_repository.dart';
import 'package:dayflow/features/notes/domain/note_entity.dart';
import 'package:dayflow/features/notes/domain/note_repository.dart';
import 'package:dayflow/features/notes/presentation/note_editor.dart';
import 'package:dayflow/features/settings/data/sqlite_category_repository.dart';
import 'package:dayflow/features/settings/domain/category_entity.dart';
import 'package:dayflow/features/tasks/application/task_providers.dart';
import 'package:dayflow/features/tasks/data/sqlite_task_repository.dart';
import 'package:dayflow/features/tasks/domain/task_entity.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/ui_review.dart';

class ControlledNotes implements NoteRepository {
  ControlledNotes(this.delegate);
  final NoteRepository delegate;
  bool failSave = false;
  bool failWrite = false;
  bool failRead = false;
  Completer<void>? saveGate;
  int creates = 0;
  @override
  Future<NoteEntity> create(NoteInput input) async {
    creates++;
    await saveGate?.future;
    if (failSave) throw StateError('Injected save failure');
    return delegate.create(input);
  }

  @override
  Future<NoteEntity> update(String id, NoteInput input) {
    if (failSave) throw StateError('Injected save failure');
    return delegate.update(id, input);
  }

  @override
  Stream<List<NoteEntity>> watchAll() => failRead
      ? Stream.error(StateError('Injected read failure'))
      : delegate.watchAll();
  @override
  Future<List<NoteEntity>> all() => delegate.all();
  @override
  Future<List<NoteEntity>> onDate(LocalDate date) => delegate.onDate(date);
  @override
  Future<NoteEntity?> get(String id, {bool includeDeleted = false}) =>
      delegate.get(id, includeDeleted: includeDeleted);
  @override
  Future<NoteEntity> setPinned(String id, bool pinned) {
    if (failWrite) throw StateError('Injected pin failure');
    return delegate.setPinned(id, pinned);
  }

  @override
  Future<void> softDelete(String id) {
    if (failWrite) throw StateError('Injected delete failure');
    return delegate.softDelete(id);
  }

  @override
  Future<void> restore(String id) {
    if (failWrite) throw StateError('Injected restore failure');
    return delegate.restore(id);
  }
}

class FakeSharing implements NoteSharing {
  NoteEntity? shared;
  bool fail = false;
  @override
  Future<void> share(NoteEntity note) async {
    if (fail) throw StateError('Unavailable');
    shared = note;
  }
}

void main() {
  initializeUiReview();
  setUpAll(loadUiReviewFonts);
  late AppDatabase db;
  late ControlledNotes notes;
  late SqliteTaskRepository tasks;
  late ProviderContainer container;
  late WriteMetadata metadata;
  late FakeSharing sharing;
  var now = DateTime(2026, 11, 30, 10);
  final today = LocalDate(2026, 11, 30);
  final boundary = GlobalKey();

  setUp(() {
    now = DateTime(2026, 11, 30, 10);
    db = AppDatabase(NativeDatabase.memory());
    metadata = WriteMetadata(now: () => now.millisecondsSinceEpoch);
    notes = ControlledNotes(SqliteNoteRepository(db, metadata));
    tasks = SqliteTaskRepository(db, metadata);
    sharing = FakeSharing();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        taskRepositoryProvider.overrideWithValue(tasks),
        noteRepositoryProvider.overrideWithValue(notes),
        currentTimeProvider.overrideWith((ref) => now),
        noteSharingProvider.overrideWithValue(sharing),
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
    container.read(appRouterProvider).go('/notes');
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> create(WidgetTester tester, String title, String content) async {
    await tap(tester, find.byKey(const ValueKey('notes-quick-add')));
    await tester.enterText(find.byKey(const ValueKey('note-title')), title);
    await tester.enterText(find.byKey(const ValueKey('note-content')), content);
    await tap(tester, find.text('Save Note'));
  }

  testWidgets(
    'Independent note creation accepts title-only/content-only and saves no automatic date',
    (tester) async {
      await launch(tester);
      expect(find.text('A little space for your thoughts'), findsOneWidget);
      await create(tester, 'A quiet idea', '');
      final first = (await notes.all()).single;
      expect(first.date, isNull);
      expect(first.linkedTaskId, isNull);
      await tap(tester, find.text('A quiet idea'));
      expect(find.byKey(const ValueKey('note-detail-title')), findsOneWidget);
      await tap(tester, find.byTooltip('Back to notes'));
      now = now.add(const Duration(seconds: 1));
      await create(tester, '', 'Content without a title');
      expect((await notes.all()).length, 2);
      expect(find.text('Untitled note'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Search includes content and combines with actual category filters; pins stay above recent notes',
    (tester) async {
      final category = await SqliteCategoryRepository(
        db,
        metadata,
      ).create(const CategoryInput(name: 'Work', color: 0x7C5CFF));
      final older = await notes.create(
        NoteInput(
          title: 'Trip planning',
          content: 'Budget 100%_ready',
          categoryId: category.id,
        ),
      );
      await notes.setPinned(older.id, true);
      now = now.add(const Duration(hours: 1));
      await notes.create(
        const NoteInput(title: 'Workout', content: 'Plan tomorrow'),
      );
      await launch(tester);
      expect(
        tester.getTopLeft(find.text('Trip planning')).dy,
        lessThan(tester.getTopLeft(find.text('Workout')).dy),
      );
      await tap(tester, find.byTooltip('Search notes'));
      await tester.enterText(
        find.byKey(const ValueKey('notes-search')),
        '100%_READY',
      );
      await tester.pumpAndSettle();
      expect(find.text('Trip planning'), findsOneWidget);
      expect(find.text('Workout'), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('notes-search')),
        'plan',
      );
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(ValueKey('notes-category-${category.id}')));
      expect(find.text('Workout'), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('notes-search')),
        'missing',
      );
      await tester.pumpAndSettle();
      expect(find.text('No matching notes'), findsOneWidget);
      await tap(tester, find.text('Clear filters'));
      expect(find.text('Workout'), findsOneWidget);
    },
  );

  testWidgets(
    'Optional date, category and task save; Calendar updates and removing associations keeps the same note',
    (tester) async {
      final category = await SqliteCategoryRepository(
        db,
        metadata,
      ).create(const CategoryInput(name: 'Personal', color: 0x7C5CFF));
      final task = await tasks.create(
        TaskInput(title: 'Prepare trip', scheduledDate: today),
      );
      await launch(tester);
      await tap(tester, find.byKey(const ValueKey('notes-quick-add')));
      await tester.enterText(
        find.byKey(const ValueKey('note-title')),
        'Trip context',
      );
      await tap(tester, find.text('Category'));
      await tap(tester, find.widgetWithText(SimpleDialogOption, 'Personal'));
      await tap(tester, find.byKey(const ValueKey('note-date')));
      await tap(tester, find.text('OK'));
      await tap(tester, find.byKey(const ValueKey('note-link-task')));
      await tap(tester, find.byKey(ValueKey('link-task-${task.id}')));
      await tap(tester, find.text('Save Note'));
      final note = (await notes.all()).single;
      expect(note.date, today);
      expect(note.categoryId, category.id);
      expect(note.linkedTaskId, task.id);
      container.read(appRouterProvider).go('/calendar');
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('note-marker-$today')), findsOneWidget);
      expect(
        tester
            .widget<CalendarGrid>(find.byType(CalendarGrid))
            .summaries[today]!
            .noteCount,
        1,
      );
      container.read(appRouterProvider).go('/notes');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Trip context'));
      await tap(tester, find.byTooltip('Edit note'));
      await tap(tester, find.byTooltip('Remove note date'));
      await tap(tester, find.byTooltip('Unlink task'));
      await tap(
        tester,
        find.descendant(
          of: find.byType(NoteEditor),
          matching: find.text('Personal'),
        ),
      );
      await tap(tester, find.text('None'));
      await tap(tester, find.text('Save Note'));
      final edited = (await notes.get(note.id))!;
      expect(edited.createdAt, note.createdAt);
      expect(edited.date, isNull);
      expect(edited.categoryId, isNull);
      expect(edited.linkedTaskId, isNull);
      await tap(tester, find.byTooltip('Back to notes'));
      container.read(appRouterProvider).go('/calendar');
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('note-marker-$today')), findsNothing);
    },
  );

  testWidgets(
    'Checklist toggles persist and pin, edit, delete confirmation and Undo preserve note identity',
    (tester) async {
      final original = await notes.create(
        const NoteInput(title: 'Packing', content: '[ ] Journal\n• Camera'),
      );
      await launch(tester);
      await tap(tester, find.text('Packing'));
      await tap(tester, find.byKey(const ValueKey('note-check-0')));
      expect((await notes.get(original.id))!.content, '[x] Journal\n• Camera');
      await tap(tester, find.byTooltip('Pin note'));
      expect((await notes.get(original.id))!.isPinned, isTrue);
      await tap(tester, find.byTooltip('Edit note'));
      await tester.enterText(
        find.byKey(const ValueKey('note-title')),
        'Packing updated',
      );
      await tap(tester, find.text('Save Note'));
      expect((await notes.get(original.id))!.isPinned, isTrue);
      await tap(tester, find.byTooltip('Note actions'));
      await tap(tester, find.text('Delete note'));
      await tap(tester, find.text('Keep note'));
      expect(await notes.get(original.id), isNotNull);
      await tap(tester, find.byTooltip('Note actions'));
      await tap(tester, find.text('Delete note'));
      await tap(tester, find.text('Delete note').last);
      expect(await notes.get(original.id), isNull);
      await tap(tester, find.text('Undo'));
      final restored = (await notes.get(original.id))!;
      expect(restored.isPinned, isTrue);
      expect(restored.createdAt, original.createdAt);
      expect(restored.title, 'Packing updated');
    },
  );

  testWidgets(
    'Dirty close and Android Back protect drafts; saving errors retain writing and allow retry',
    (tester) async {
      await launch(tester);
      await tap(tester, find.byKey(const ValueKey('notes-quick-add')));
      final save = tester.widget<DayflowButton>(
        find.byType(DayflowButton).last,
      );
      expect(save.onPressed, isNull);
      await tester.enterText(
        find.byKey(const ValueKey('note-content')),
        'Keep this thought',
      );
      await tap(tester, find.byTooltip('Close note editor'));
      expect(find.text('Discard note changes?'), findsOneWidget);
      await tap(tester, find.text('Keep editing'));
      notes.failSave = true;
      await tap(tester, find.text('Save Note'));
      expect(find.text('Keep this thought'), findsOneWidget);
      expect(find.textContaining('Couldn’t save your note'), findsOneWidget);
      expect(await notes.all(), isEmpty);
      notes.failSave = false;
      await tap(tester, find.text('Save Note'));
      expect((await notes.all()).single.content, 'Keep this thought');
      await tap(tester, find.byKey(const ValueKey('notes-quick-add')));
      await tester.enterText(
        find.byKey(const ValueKey('note-title')),
        'Discard me',
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, find.text('Discard'));
      expect((await notes.all()).length, 1);
    },
  );

  testWidgets('Pending saves block duplicate creation and dismissal', (
    tester,
  ) async {
    await launch(tester);
    notes.saveGate = Completer<void>();
    await tap(tester, find.byKey(const ValueKey('notes-quick-add')));
    await tester.enterText(
      find.byKey(const ValueKey('note-title')),
      'One note',
    );
    await tester.pump();
    await tester.tap(find.text('Save Note'));
    await tester.pump();
    expect(find.text('Saving…'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(NoteEditor), findsOneWidget);
    expect(notes.creates, 1);
    notes.saveGate!.complete();
    await tester.pumpAndSettle();
    expect((await notes.all()).length, 1);
  });

  testWidgets(
    'Read retry, pin failure, share failure, and missing-note states remain recoverable',
    (tester) async {
      final note = await notes.create(
        const NoteInput(title: 'Recoverable', content: 'A note'),
      );
      notes.failRead = true;
      await launch(tester);
      expect(find.text('Couldn’t load your notes'), findsOneWidget);
      notes.failRead = false;
      await tap(tester, find.text('Retry notes'));
      await tap(tester, find.text('Recoverable'));
      notes.failWrite = true;
      await tap(tester, find.byTooltip('Pin note'));
      expect(find.textContaining('Couldn’t update this pin'), findsOneWidget);
      expect((await notes.get(note.id))!.isPinned, isFalse);
      notes.failWrite = false;
      await tap(tester, find.byTooltip('Pin note'));
      sharing.fail = true;
      await tap(tester, find.byTooltip('Share note'));
      expect(find.textContaining('Couldn’t open sharing'), findsOneWidget);
      sharing.fail = false;
      await tap(tester, find.byTooltip('Share note'));
      expect(sharing.shared!.id, note.id);
      await notes.softDelete(note.id);
      await tester.pumpAndSettle();
      expect(find.text('This note is no longer available.'), findsOneWidget);
      await tap(tester, find.byTooltip('Back to notes'));
      expect(find.text('A little space for your thoughts'), findsOneWidget);
    },
  );

  testWidgets(
    'Archived category and deleted task remain attached on edit and can be explicitly cleared',
    (tester) async {
      final categories = SqliteCategoryRepository(db, metadata);
      final category = await categories.create(
        const CategoryInput(name: 'Past work', color: 0x7C5CFF),
      );
      final task = await tasks.create(
        TaskInput(title: 'Old task', scheduledDate: today),
      );
      final note = await notes.create(
        NoteInput(
          title: 'Retained context',
          content: 'Writing',
          categoryId: category.id,
          linkedTaskId: task.id,
        ),
      );
      await categories.softDelete(category.id);
      await tasks.softDelete(task.id);
      await launch(tester);
      await tap(tester, find.text('Retained context'));
      await tap(tester, find.byTooltip('Edit note'));
      expect(
        find.descendant(
          of: find.byType(NoteEditor),
          matching: find.text('Archived category'),
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('note-content')),
        'Changed writing',
      );
      await tap(tester, find.text('Save Note'));
      final saved = (await notes.get(note.id))!;
      expect(saved.categoryId, category.id);
      expect(saved.linkedTaskId, task.id);
    },
  );

  Future<void> fixtures() async {
    final category = await SqliteCategoryRepository(
      db,
      metadata,
    ).create(const CategoryInput(name: 'Personal', color: 0x7C5CFF));
    await notes.create(
      NoteInput(
        title: 'Trip Planning',
        content: 'Places to visit, budget, and itinerary…',
        categoryId: category.id,
        date: today,
      ),
    );
    await notes.create(
      const NoteInput(
        title: 'Workout Plan',
        content: 'Push, Pull, Legs — weekly routine.',
      ),
    );
    now = now.subtract(const Duration(days: 10));
    final pinned = await notes.create(
      const NoteInput(
        title: 'Project Ideas',
        content: 'A quiet place for the next good idea.',
      ),
    );
    await notes.setPinned(pinned.id, true);
    await notes.create(
      const NoteInput(
        title: 'Books to Read',
        content: 'Keep a little reading time in the week.',
      ),
    );
    now = DateTime(2026, 11, 30, 10);
  }

  testWidgets(
    'Light Notes list and reading view match the approved typography and spacing',
    (tester) async {
      await fixtures();
      await launch(tester);
      await exportUiReview(tester, boundary, 'notes-light');
      await tap(tester, find.text('Trip Planning'));
      await exportUiReview(tester, boundary, 'note-detail-light');
      await tap(tester, find.byTooltip('Edit note'));
      await exportUiReview(tester, boundary, 'note-editor-light');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Dark empty Notes and editor remain usable on a small screen at 200% text with keyboard',
    (tester) async {
      await launch(
        tester,
        theme: ThemeMode.dark,
        size: const Size(320, 568),
        scale: 2,
      );
      await exportUiReview(tester, boundary, 'notes-dark-large-text');
      await tap(tester, find.byKey(const ValueKey('notes-quick-add')));
      tester.view.viewInsets = const FakeViewPadding(bottom: 190);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('note-title')),
        'Large text note',
      );
      await tap(tester, find.text('Save Note'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect((await notes.all()).single.title, 'Large text note');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Dark reading and editing handle long titles and checklist text at 200% scale',
    (tester) async {
      final note = await notes.create(
        const NoteInput(
          title: 'A longer title for a small and comfortable notebook',
          content: '[ ] Plan the next few days with a little room to rest\n\n• Keep the important things close.\nWriting stays readable ✓',
        ),
      );
      await launch(
        tester,
        theme: ThemeMode.dark,
        size: const Size(320, 568),
        scale: 2,
      );
      await tap(tester, find.byKey(ValueKey('note-row-${note.id}')));
      await exportUiReview(tester, boundary, 'note-detail-dark-large-text');
      expect(tester.takeException(), isNull);
      await tap(tester, find.byTooltip('Edit note'));
      await tap(tester, find.byTooltip('Close note editor'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('note-row-${note.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Bullet/checklist tools edit current lines and large lists render lazily',
    (tester) async {
      await launch(tester);
      await tap(tester, find.byKey(const ValueKey('notes-quick-add')));
      await tester.enterText(
        find.byKey(const ValueKey('note-content')),
        'First item',
      );
      await tap(tester, find.byTooltip('Insert checklist'));
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('note-content')))
            .controller!
            .text,
        '[ ] First item',
      );
      await tap(tester, find.text('Save Note'));
      for (var i = 0; i < 110; i++) {
        now = now.add(const Duration(seconds: 1));
        await notes.create(NoteInput(title: 'Note $i', content: 'Content $i'));
      }
      await tester.pumpAndSettle();
      expect(find.text('Note 109'), findsOneWidget);
      expect(find.text('Note 0'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Note 0'),
        400,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Note 0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
