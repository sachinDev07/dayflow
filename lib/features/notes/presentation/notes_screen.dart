import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/utils/local_date.dart';
import '../../../core/widgets/dayflow_button.dart';
import '../../../core/widgets/dayflow_empty_state.dart';
import '../../../core/widgets/dayflow_quick_add_button.dart';
import '../../../database/database_providers.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/presentation/date_labels.dart';
import '../application/note_providers.dart';
import '../domain/note_entity.dart';
import '../domain/note_list.dart';
import 'note_actions.dart';
import 'note_editor.dart';

class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});
  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final Set<String> _busy = {};
  bool _searching = false;
  String? _categoryId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _search.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.invalidate(currentTimeProvider);
  }

  void _message(String text, {VoidCallback? retry}) {
    _messenger.currentState?.hideCurrentSnackBar();
    _messenger.currentState?.showSnackBar(
      SnackBar(
        content: Text(text),
        action: retry == null
            ? null
            : SnackBarAction(label: 'Retry', onPressed: retry),
      ),
    );
  }

  void _undo(String id) {
    _messenger.currentState?.hideCurrentSnackBar();
    _messenger.currentState?.showSnackBar(
      SnackBar(
        content: const Text('Note deleted'),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(label: 'Undo', onPressed: () => _restore(id)),
      ),
    );
  }

  Future<void> _restore(String id) async {
    try {
      await ref.read(noteRepositoryProvider).restore(id);
    } catch (_) {
      if (mounted) {
        _message('Couldn’t restore your note.', retry: () => _restore(id));
      }
    }
  }

  Future<void> _action(NoteEntity note, String action) async {
    if (_busy.contains(note.id)) return;
    setState(() => _busy.add(note.id));
    try {
      if (action == 'pin') {
        await ref
            .read(noteRepositoryProvider)
            .setPinned(note.id, !note.isPinned);
      } else if (await confirmNoteDeletion(context) && mounted) {
        await ref.read(noteRepositoryProvider).softDelete(note.id);
        if (mounted) _undo(note.id);
      }
    } catch (_) {
      if (mounted) _message('Couldn’t update your note. Try again.');
    } finally {
      if (mounted) setState(() => _busy.remove(note.id));
    }
  }

  Future<void> _open(NoteEntity note) async {
    final deletedId = await context.push<String>('/notes/${note.id}');
    if (mounted && deletedId != null) _undo(deletedId);
  }

  Widget _categoryChip(String label, String? id) {
    final colors = DayflowColors.of(context);
    final selected = _categoryId == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        key: ValueKey('notes-category-$id'),
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: colors.actionEnd,
        backgroundColor: colors.surface,
        labelStyle: TextStyle(
          color: selected ? colors.onAction : colors.text,
          fontSize: 12,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: selected ? colors.actionEnd : colors.divider),
        onSelected: (_) => setState(() => _categoryId = id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notesProvider);
    final categories = ref.watch(activeCategoriesProvider);
    final available = categories.asData?.value ?? [];
    final today = LocalDate.fromDateTime(ref.watch(currentTimeProvider));
    final colors = DayflowColors.of(context);
    final visible = filterNotes(
      state.asData?.value ?? [],
      query: _search.text,
      categoryId: _categoryId,
    );
    final rows = <(String?, NoteEntity?)>[];
    String? previous;
    for (final note in visible) {
      final group = noteGroup(note, today);
      if (group != previous) {
        rows.add((group, null));
        previous = group;
      }
      rows.add((null, note));
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ScaffoldMessenger(
          key: _messenger,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: CustomScrollView(
              key: const PageStorageKey('notes-scroll'),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Notes',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ),
                            IconButton(
                              tooltip: _searching
                                  ? 'Close notes search'
                                  : 'Search notes',
                              icon: Icon(
                                _searching ? LucideIcons.x : LucideIcons.search,
                                size: 22,
                              ),
                              onPressed: () => setState(() {
                                _searching = !_searching;
                                if (!_searching) _search.clear();
                              }),
                            ),
                          ],
                        ),
                        const Text('Capture ideas, thoughts and plans.'),
                        if (_searching)
                          Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: TextField(
                              key: const ValueKey('notes-search'),
                              controller: _search,
                              autofocus: true,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: 'Search notes',
                                hintText: 'Search titles and content',
                                prefixIcon: const Icon(
                                  LucideIcons.search,
                                  size: 18,
                                ),
                                suffixIcon: IconButton(
                                  tooltip: 'Clear notes search',
                                  onPressed: () => setState(_search.clear),
                                  icon: const Icon(LucideIcons.x, size: 18),
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 16),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _categoryChip('All', null),
                              for (final category in available)
                                _categoryChip(category.name, category.id),
                              if (_categoryId != null &&
                                  !available.any((c) => c.id == _categoryId))
                                _categoryChip('Archived category', _categoryId),
                            ],
                          ),
                        ),
                        if (categories.hasError)
                          TextButton(
                            onPressed: () =>
                                ref.invalidate(activeCategoriesProvider),
                            child: const Text('Retry categories'),
                          ),
                      ],
                    ),
                  ),
                ),
                ...state.when(
                  loading: () => [
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                  ],
                  error: (error, stack) => [
                    SliverPadding(
                      padding: const EdgeInsets.all(24),
                      sliver: SliverToBoxAdapter(
                        child: DayflowEmptyState(
                          title: 'Couldn’t load your notes',
                          description: 'Please try again. Your saved notes have not been removed.',
                          icon: LucideIcons.cloudOff,
                          action: DayflowButton(
                            label: 'Retry notes',
                            onPressed: () => ref.invalidate(notesProvider),
                          ),
                        ),
                      ),
                    ),
                  ],
                  data: (notes) => visible.isEmpty
                      ? [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(24, 54, 24, 24),
                            sliver: SliverToBoxAdapter(
                              child: DayflowEmptyState(
                                title: notes.isEmpty
                                    ? 'A little space for your thoughts'
                                    : 'No matching notes',
                                description: notes.isEmpty
                                    ? 'Capture an idea, make a list, or plan something good.'
                                    : 'Try another search or choose a different category.',
                                icon: LucideIcons.notebookPen,
                                action: notes.isEmpty
                                    ? DayflowButton(
                                        label: 'Create Note',
                                        icon: LucideIcons.plus,
                                        onPressed: () =>
                                            showNoteEditor(context),
                                      )
                                    : TextButton(
                                        onPressed: () => setState(() {
                                          _search.clear();
                                          _categoryId = null;
                                        }),
                                        child: const Text('Clear filters'),
                                      ),
                              ),
                            ),
                          ),
                        ]
                      : [
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            sliver: SliverList.builder(
                              itemCount: rows.length,
                              itemBuilder: (context, index) {
                                final (heading, note) = rows[index];
                                if (heading != null) {
                                  return Padding(
                                    padding: const EdgeInsets.only(
                                      top: 20,
                                      bottom: 8,
                                    ),
                                    child: Text(
                                      heading,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  );
                                }
                                final record = note!;
                                final category = available
                                    .where((c) => c.id == record.categoryId)
                                    .firstOrNull;
                                final modified = LocalDate.fromDateTime(
                                  DateTime.fromMillisecondsSinceEpoch(
                                    record.updatedAt,
                                  ),
                                );
                                return Container(
                                  key: ValueKey('note-row-${record.id}'),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(color: colors.divider),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: InkWell(
                                          onTap: () => _open(record),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 14,
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Container(
                                                  width: 42,
                                                  height: 42,
                                                  decoration: BoxDecoration(
                                                    color: colors.accentSurface,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                  ),
                                                  child: Icon(
                                                    record.isPinned
                                                        ? LucideIcons.pin
                                                        : LucideIcons.fileText,
                                                    size: 22,
                                                    color: colors.purple,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        noteTitle(record),
                                                        maxLines: 2,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .titleMedium
                                                            ?.copyWith(
                                                              fontSize: 15,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                      ),
                                                      if (record
                                                          .content
                                                          .isNotEmpty)
                                                        Padding(
                                                          padding:
                                                              const EdgeInsets.only(
                                                                top: 4,
                                                              ),
                                                          child: Text(
                                                            notePreview(
                                                              record.content,
                                                            ),
                                                            maxLines: 2,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .textTheme
                                                                    .bodyMedium
                                                                    ?.copyWith(
                                                                      fontSize:
                                                                          12,
                                                                    ),
                                                          ),
                                                        ),
                                                      const SizedBox(height: 7),
                                                      Wrap(
                                                        spacing: 6,
                                                        runSpacing: 4,
                                                        children: [
                                                          Text(
                                                            modified == today
                                                                ? 'Today'
                                                                : dateLabel(
                                                                    context,
                                                                    modified,
                                                                  ),
                                                            style:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .textTheme
                                                                    .bodyMedium
                                                                    ?.copyWith(
                                                                      fontSize:
                                                                          11,
                                                                    ),
                                                          ),
                                                          if (record
                                                                  .categoryId !=
                                                              null)
                                                            Text(
                                                              '• ${category?.name ?? 'Archived category'}',
                                                              style: TextStyle(
                                                                color: colors
                                                                    .purple,
                                                                fontSize: 11,
                                                              ),
                                                            ),
                                                          if (record.date !=
                                                              null)
                                                            Icon(
                                                              LucideIcons
                                                                  .calendarDays,
                                                              size: 13,
                                                              semanticLabel:
                                                                  'Dated note: ${dateLabel(context, record.date!)}',
                                                            ),
                                                          if (record
                                                                  .linkedTaskId !=
                                                              null)
                                                            const Icon(
                                                              LucideIcons.link,
                                                              size: 13,
                                                              semanticLabel: 'Linked to a task',
                                                            ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      PopupMenuButton<String>(
                                        key: ValueKey('note-menu-${record.id}'),
                                        tooltip:
                                            'Actions for ${noteTitle(record)}',
                                        enabled: !_busy.contains(record.id),
                                        onSelected: (action) =>
                                            _action(record, action),
                                        itemBuilder: (context) => [
                                          PopupMenuItem(
                                            value: 'pin',
                                            child: Text(
                                              record.isPinned
                                                  ? 'Unpin note'
                                                  : 'Pin note',
                                            ),
                                          ),
                                          const PopupMenuItem(
                                            value: 'delete',
                                            child: Text('Delete note'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 120)),
              ],
            ),
            floatingActionButton: DayflowQuickAddButton(
              key: const ValueKey('notes-quick-add'),
              tooltip: 'Create note',
              onPressed: () => showNoteEditor(context),
            ),
          ),
        ),
      ),
    );
  }
}
