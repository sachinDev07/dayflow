import 'dart:async';

import 'package:dayflow/core/utils/local_date.dart';
import 'package:dayflow/database/app_database.dart';
import 'package:dayflow/database/daos/calendar_dao.dart';
import 'package:dayflow/database/write_metadata.dart';
import 'package:dayflow/features/calendar/data/sqlite_calendar_repository.dart';
import 'package:dayflow/features/calendar/domain/calendar_month.dart';
import 'package:dayflow/features/calendar/domain/calendar_repository.dart';
import 'package:dayflow/features/notes/data/sqlite_note_repository.dart';
import 'package:dayflow/features/notes/domain/note_entity.dart';
import 'package:dayflow/features/tasks/data/sqlite_task_repository.dart';
import 'package:dayflow/features/tasks/domain/task_entity.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late SqliteTaskRepository tasks;
  late SqliteNoteRepository notes;
  late SqliteCalendarRepository calendar;
  final month = CalendarMonth(2026, 11);
  final day = LocalDate(2026, 11, 26);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    final metadata = WriteMetadata();
    tasks = SqliteTaskRepository(db, metadata);
    notes = SqliteNoteRepository(db, metadata);
    calendar = SqliteCalendarRepository(CalendarDao(db));
  });
  tearDown(() => db.close());

  test('Range aggregates actual dated records, includes completed tasks and visible spillover', () async {
    for (var i = 0; i < 110; i++) {
      await tasks.create(TaskInput(title: 'Task $i', scheduledDate: day));
    }
    final completed = await tasks.create(
      TaskInput(title: 'Complete', scheduledDate: day),
    );
    await tasks.setCompleted(completed.id, true);
    final deleted = await tasks.create(
      TaskInput(title: 'Delete', scheduledDate: day),
    );
    await tasks.softDelete(deleted.id);
    await tasks.create(
      TaskInput(title: 'Adjacent', scheduledDate: month.firstVisibleDay),
    );
    await tasks.create(
      TaskInput(
        title: 'Outside',
        scheduledDate: month.firstVisibleDay.addDays(-1),
      ),
    );
    await notes.create(NoteInput(content: 'Dated', date: day));
    await notes.create(NoteInput(content: 'Dated too', date: day));
    await notes.create(
      NoteInput(content: 'Undated', linkedTaskId: completed.id),
    );
    final deletedNote = await notes.create(
      NoteInput(content: 'Delete', date: day),
    );
    await notes.softDelete(deletedNote.id);
    final summary = await calendar.watchMonth(month).first;
    expect(summary.length, 2);
    final selected = summary.singleWhere((item) => item.date == day);
    expect(selected.taskCount, 111);
    expect(selected.noteCount, 2);
    expect(
      summary
          .singleWhere((item) => item.date == month.firstVisibleDay)
          .taskCount,
      1,
    );
  });

  test(
    'Markers react to create, move, deletion and undo in both tables',
    () async {
      final iterator = StreamIterator<List<CalendarDaySummary>>(
        calendar.watchMonth(month),
      );
      addTearDown(iterator.cancel);
      Future<List<CalendarDaySummary>> next() async {
        expect(await iterator.moveNext(), isTrue);
        return iterator.current;
      }

      expect(await next(), isEmpty);
      final task = await tasks.create(
        TaskInput(title: 'Reactive', scheduledDate: day),
      );
      expect((await next()).single.taskCount, 1);
      final note = await notes.create(NoteInput(content: 'Note', date: day));
      expect((await next()).single.noteCount, 1);
      await tasks.update(
        task.id,
        TaskInput(title: task.title, scheduledDate: day.addDays(1)),
      );
      final moved = await next();
      expect(moved.singleWhere((item) => item.date == day).taskCount, 0);
      expect(
        moved.singleWhere((item) => item.date == day.addDays(1)).taskCount,
        1,
      );
      await tasks.softDelete(task.id);
      expect((await next()).single.date, day);
      await tasks.restore(task.id);
      expect((await next()).length, 2);
      await notes.update(note.id, const NoteInput(content: 'Now undated'));
      expect((await next()).single.date, day.addDays(1));
      await notes.update(note.id, NoteInput(content: 'Dated again', date: day));
      expect((await next()).length, 2);
      await notes.softDelete(note.id);
      expect((await next()).length, 1);
      await notes.restore(note.id);
      expect((await next()).length, 2);
    },
  );

  test(
    'Empty and maximum-year grids read the v1 schema without changing it',
    () async {
      expect(await calendar.watchMonth(CalendarMonth(9999, 12)).first, isEmpty);
      final far = LocalDate(9999, 12, 31);
      await notes.create(NoteInput(content: 'Future note', date: far));
      final last =
          (await calendar.watchMonth(CalendarMonth(9999, 12)).first).single;
      expect(last.date, far);
      expect(last.taskCount, 0);
      expect(last.noteCount, 1);
      expect(db.schemaVersion, 1);
    },
  );
}
