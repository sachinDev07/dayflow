import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/note_entity.dart';

abstract interface class NoteSharing {
  Future<void> share(NoteEntity note);
}

final noteSharingProvider = Provider<NoteSharing>(
  (ref) => const AndroidNoteSharing(),
);

/// Native transport stays outside presentation. Opening the chooser is not a
/// delivery receipt: Android and the user decide what happens afterward.
final class AndroidNoteSharing implements NoteSharing {
  const AndroidNoteSharing();
  static const channel = MethodChannel('com.dayflow.dayflow/share');

  @override
  Future<void> share(NoteEntity note) =>
      channel.invokeMethod<void>('shareText', {
        'title': note.title ?? 'DAYFLOW note',
        'text': [
          if (note.title != null) note.title!,
          if (note.content.isNotEmpty) note.content,
        ].join('\n\n'),
      });
}
