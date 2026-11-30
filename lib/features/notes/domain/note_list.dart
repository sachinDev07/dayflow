import '../../../core/utils/local_date.dart';
import 'note_entity.dart';

/// Search treats punctuation literally and never changes repository ordering.
List<NoteEntity> filterNotes(
  List<NoteEntity> notes, {
  String query = '',
  String? categoryId,
}) {
  final needle = query.trim().toLowerCase();
  return notes
      .where(
        (note) =>
            (categoryId == null || note.categoryId == categoryId) &&
            (needle.isEmpty ||
                '${note.title ?? ''}\n${note.content}'.toLowerCase().contains(
                  needle,
                )),
      )
      .toList(growable: false);
}

String noteTitle(NoteEntity note) => note.title ?? 'Untitled note';

String noteGroup(NoteEntity note, LocalDate today) {
  if (note.isPinned) return 'Pinned';
  final date = LocalDate.fromDateTime(
    DateTime.fromMillisecondsSinceEpoch(note.updatedAt),
  );
  if (date == today) return 'Today';
  final age = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
  if (age == 1) return 'Yesterday';
  if (age >= 2 && age < 7) return 'This week';
  return 'Older';
}

String notePreview(String content) => content
    .replaceAll(RegExp(r'(^|\n)\s*(?:• |\[[ xX]\] )'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
