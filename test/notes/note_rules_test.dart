import 'dart:io';

import 'package:dayflow/core/utils/local_date.dart';
import 'package:dayflow/database/app_database.dart';
import 'package:dayflow/database/write_metadata.dart';
import 'package:dayflow/features/notes/data/sqlite_note_repository.dart';
import 'package:dayflow/features/notes/domain/note_entity.dart';
import 'package:dayflow/features/notes/domain/note_list.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dayflow/features/notes/application/note_sharing.dart';

import '../database/test_cleanup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Search is case-insensitive, literal, spans title/content, and preserves pin order', () {
    NoteEntity note(
      String id,
      String title,
      String content, {
      String? category,
      bool pinned = false,
    }) => NoteEntity(
      id: id,
      title: title,
      content: content,
      categoryId: category,
      isPinned: pinned,
      createdAt: 0,
      updatedAt: 0,
    );
    final notes = [
      note('1', 'Pinned', 'Plan 100%_ready', category: 'work', pinned: true),
      note('2', 'Plan trip', 'Bring journal'),
      note('3', 'Other', 'PLAN 100%_READY'),
    ];
    expect(filterNotes(notes, query: ' PLAN ').map((n) => n.id), [
      '1',
      '2',
      '3',
    ]);
    expect(filterNotes(notes, query: '100%_ready').map((n) => n.id), [
      '1',
      '3',
    ]);
    expect(
      filterNotes(notes, query: 'plan', categoryId: 'work').single.id,
      '1',
    );
    expect(filterNotes(notes, query: 'no match'), isEmpty);
  });

  test(
    'Grouping uses modification dates, pins first, and handles a year boundary',
    () {
      NoteEntity note(DateTime date, {bool pinned = false}) => NoteEntity(
        id: 'n',
        content: 'x',
        isPinned: pinned,
        createdAt: 0,
        updatedAt: date.millisecondsSinceEpoch,
      );
      final today = LocalDate(2027, 1, 1);
      expect(
        noteGroup(note(DateTime(2026, 1, 1), pinned: true), today),
        'Pinned',
      );
      expect(noteGroup(note(DateTime(2027, 1, 1)), today), 'Today');
      expect(noteGroup(note(DateTime(2026, 12, 31)), today), 'Yesterday');
      expect(noteGroup(note(DateTime(2026, 12, 29)), today), 'This week');
      expect(noteGroup(note(DateTime(2026, 12, 1)), today), 'Older');
      expect(notePreview('• Plan\n[ ] Pack\n[x] Book'), 'Plan Pack Book');
    },
  );

  test('Notes reject empty writes and preserve content, IDs, pin and date after reopening the file', () async {
    final directory = await Directory.systemTemp.createTemp('dayflow-m6-');
    AppDatabase? db;
    try {
      final file = File('${directory.path}/notes.sqlite');
      db = AppDatabase(NativeDatabase(file));
      var now = 1800000000000;
      final metadata = WriteMetadata(now: () => now);
      var repository = SqliteNoteRepository(db, metadata);
      await expectLater(
        repository.create(const NoteInput(title: ' ', content: '\n')),
        throwsArgumentError,
      );
      final note = await repository.create(
        const NoteInput(title: '  Title only  ', content: ''),
      );
      expect(note.title, 'Title only');
      await repository.setPinned(note.id, true);
      now += 5000;
      await repository.update(
        note.id,
        NoteInput(
          content: '• Unicode ✓\n[ ] Pack\n[x] Book',
          date: LocalDate(2026, 12, 31),
        ),
      );
      await expectLater(
        repository.update(note.id, const NoteInput(content: ' ')),
        throwsArgumentError,
      );
      await db.close();
      db = AppDatabase(NativeDatabase(file));
      repository = SqliteNoteRepository(db, metadata);
      final reopened = (await repository.get(note.id))!;
      expect(reopened.title, isNull);
      expect(reopened.content, '• Unicode ✓\n[ ] Pack\n[x] Book');
      expect(reopened.createdAt, note.createdAt);
      expect(reopened.updatedAt, now);
      expect(reopened.isPinned, isTrue);
      expect(reopened.date, LocalDate(2026, 12, 31));
      await repository.softDelete(note.id);
      expect(await repository.all(), isEmpty);
      await repository.restore(note.id);
      expect((await repository.all()).single.id, note.id);
    } finally {
      await db?.close();
      await removeOwnedTestDirectory(directory);
    }
  });

  test('Android sharing sends only the selected note text and surfaces transport failures', () async {
    MethodCall? received;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(AndroidNoteSharing.channel, (
      call,
    ) async {
      received = call;
      return null;
    });
    addTearDown(
      () =>
          messenger.setMockMethodCallHandler(AndroidNoteSharing.channel, null),
    );
    const note = NoteEntity(
      id: 'private-id',
      title: 'Packing',
      content: '[ ] Journal',
      isPinned: false,
      createdAt: 0,
      updatedAt: 0,
      categoryId: 'private-category',
    );
    await const AndroidNoteSharing().share(note);
    expect(received!.method, 'shareText');
    expect(received!.arguments, {
      'title': 'Packing',
      'text': 'Packing\n\n[ ] Journal',
    });
    messenger.setMockMethodCallHandler(
      AndroidNoteSharing.channel,
      (_) async => throw PlatformException(code: 'share_unavailable'),
    );
    await expectLater(
      const AndroidNoteSharing().share(note),
      throwsA(isA<PlatformException>()),
    );
  });
}
