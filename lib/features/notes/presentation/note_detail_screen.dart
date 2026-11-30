import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/widgets/dayflow_button.dart';
import '../../../core/widgets/dayflow_empty_state.dart';
import '../../../core/widgets/dayflow_quick_add_button.dart';
import '../../../database/database_providers.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/presentation/date_labels.dart';
import '../application/note_providers.dart';
import '../application/note_sharing.dart';
import '../domain/note_entity.dart';
import '../domain/note_list.dart';
import 'note_actions.dart';
import 'note_editor.dart';

class NoteDetailScreen extends ConsumerStatefulWidget {
  const NoteDetailScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<NoteDetailScreen> createState() => _NoteDetailScreenState();
}

class _NoteDetailScreenState extends ConsumerState<NoteDetailScreen> {
  bool _busy = false;
  bool _deleting = false;

  Future<void> _write(Future<void> Function() action, String error) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(NoteEntity note) async {
    if (_busy) return;
    setState(() => _busy = true);
    final confirmed = await confirmNoteDeletion(context);
    if (!mounted) return;
    if (!confirmed) {
      setState(() => _busy = false);
      return;
    }
    try {
      _deleting = true;
      await ref.read(noteRepositoryProvider).softDelete(note.id);
      if (mounted) context.pop(note.id);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _deleting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t delete your note. Try again.'),
          ),
        );
      }
    }
  }

  Future<void> _toggleLine(NoteEntity note, int index) => _write(() async {
    final lines = note.content.split('\n');
    final checked =
        lines[index].startsWith('[x] ') || lines[index].startsWith('[X] ');
    lines[index] = '${checked ? '[ ]' : '[x]'} ${lines[index].substring(4)}';
    await ref
        .read(noteRepositoryProvider)
        .update(
          note.id,
          NoteInput(
            title: note.title,
            content: lines.join('\n'),
            date: note.date,
            categoryId: note.categoryId,
            linkedTaskId: note.linkedTaskId,
          ),
        );
  }, 'Couldn’t save this checklist change. Try again.');

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(noteByIdProvider(widget.id));
    final note = state.asData?.value;
    final colors = DayflowColors.of(context);
    final categories = ref.watch(activeCategoriesProvider).asData?.value ?? [];
    final category = categories
        .where((c) => c.id == note?.categoryId)
        .firstOrNull;
    final linked = note?.linkedTaskId == null
        ? null
        : ref.watch(noteLinkedTaskProvider(note!.linkedTaskId!));
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to notes',
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/notes'),
          icon: const Icon(LucideIcons.arrowLeft),
        ),
        actions: [
          if (note != null) ...[
            IconButton(
              tooltip: note.isPinned ? 'Unpin note' : 'Pin note',
              onPressed: _busy
                  ? null
                  : () => _write(() async {
                      await ref
                          .read(noteRepositoryProvider)
                          .setPinned(note.id, !note.isPinned);
                    }, 'Couldn’t update this pin. Try again.'),
              icon: Icon(
                note.isPinned ? LucideIcons.pinOff : LucideIcons.pin,
                color: note.isPinned ? colors.purple : null,
              ),
            ),
            IconButton(
              tooltip: 'Share note',
              onPressed: _busy
                  ? null
                  : () => _write(
                      () => ref.read(noteSharingProvider).share(note),
                      'Couldn’t open sharing. Try again.',
                    ),
              icon: const Icon(LucideIcons.share2),
            ),
            PopupMenuButton<String>(
              tooltip: 'Note actions',
              enabled: !_busy,
              onSelected: (action) {
                if (action == 'delete') {
                  _delete(note);
                } else {
                  showNoteEditor(context, note: note);
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit note')),
                PopupMenuItem(value: 'delete', child: Text('Delete note')),
              ],
            ),
          ],
        ],
      ),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: DayflowEmptyState(
            title: 'Couldn’t load this note',
            description: 'Your saved notes have not been removed.',
            icon: LucideIcons.cloudOff,
            action: DayflowButton(
              label: 'Retry notes',
              onPressed: () => ref.invalidate(notesProvider),
            ),
          ),
        ),
        data: (record) {
          if (record == null) {
            return Center(
              child: Text(
                _deleting ? 'Deleting…' : 'This note is no longer available.',
              ),
            );
          }
          final lines = record.content.split('\n');
          return SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 120),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: colors.accentSurface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      LucideIcons.fileText,
                      color: colors.purple,
                      size: 28,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  noteTitle(record),
                  key: const ValueKey('note-detail-title'),
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontSize: 26, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (record.date != null)
                      Text(dateLabel(context, record.date!)),
                    if (record.categoryId != null)
                      Chip(
                        label: Text(category?.name ?? 'Archived category'),
                        visualDensity: VisualDensity.compact,
                      ),
                    if (record.isPinned) const Text('Pinned'),
                  ],
                ),
                if (record.linkedTaskId != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      linked?.hasError == true
                          ? 'Linked task unavailable'
                          : linked?.isLoading == true
                          ? 'Loading linked task…'
                          : 'Linked task: ${linked?.asData?.value?.title ?? 'Unavailable'}${linked?.asData?.value?.deletedAt == null ? '' : ' (deleted)'}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 14),
                for (var i = 0; i < lines.length; i++)
                  if (RegExp(r'^\[[ xX]\] ').hasMatch(lines[i]))
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          key: ValueKey('note-check-$i'),
                          semanticLabel: lines[i].substring(4),
                          value: !lines[i].startsWith('[ ] '),
                          onChanged: _busy
                              ? null
                              : (_) => _toggleLine(record, i),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              lines[i].substring(4),
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(
                                    height: 1.6,
                                    decoration: lines[i].startsWith('[ ] ')
                                        ? null
                                        : TextDecoration.lineThrough,
                                  ),
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      lines[i].isEmpty ? ' ' : lines[i],
                      style: Theme.of(context).textTheme.bodyLarge
                          ?.copyWith(height: 1.7),
                    ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: note == null
          ? null
          : DayflowQuickAddButton(
              tooltip: 'Edit note',
              onPressed: _busy
                  ? null
                  : () => showNoteEditor(context, note: note),
              icon: LucideIcons.pencil,
            ),
    );
  }
}
