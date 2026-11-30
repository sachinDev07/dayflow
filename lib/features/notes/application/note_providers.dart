import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/database_providers.dart';
import '../../tasks/domain/task_entity.dart';
import '../domain/note_entity.dart';

final notesProvider = StreamProvider.autoDispose<List<NoteEntity>>(
  (ref) => ref.watch(noteRepositoryProvider).watchAll(),
);

final noteByIdProvider = Provider.autoDispose
    .family<AsyncValue<NoteEntity?>, String>(
      (ref, id) => ref
          .watch(notesProvider)
          .whenData(
            (notes) => notes.where((note) => note.id == id).firstOrNull,
          ),
    );

final noteLinkedTaskProvider = FutureProvider.autoDispose
    .family<TaskEntity?, String>(
      (ref, id) =>
          ref.watch(taskRepositoryProvider).get(id, includeDeleted: true),
    );
