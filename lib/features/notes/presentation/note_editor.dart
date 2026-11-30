import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/utils/local_date.dart';
import '../../../core/widgets/dayflow_button.dart';
import '../../../database/database_providers.dart';
import '../../settings/domain/category_entity.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/presentation/date_labels.dart';
import '../application/note_providers.dart';
import '../domain/note_entity.dart';
import 'note_task_picker.dart';

Future<NoteEntity?> showNoteEditor(BuildContext context, {NoteEntity? note}) =>
    showModalBottomSheet<NoteEntity>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: DayflowMotion.interaction,
              reverseDuration: DayflowMotion.interaction,
            ),
      builder: (context) => NoteEditor(note: note),
    );

class NoteEditor extends ConsumerStatefulWidget {
  const NoteEditor({super.key, this.note});
  final NoteEntity? note;
  @override
  ConsumerState<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends ConsumerState<NoteEditor> {
  late final _title = TextEditingController(text: widget.note?.title ?? '')
    ..addListener(_changed);
  late final _content = TextEditingController(text: widget.note?.content ?? '')
    ..addListener(_changed);
  final _contentFocus = FocusNode();
  final _scroll = ScrollController();
  late LocalDate? _date = widget.note?.date;
  late String? _categoryId = widget.note?.categoryId;
  late String? _taskId = widget.note?.linkedTaskId;
  String? _selectedTaskTitle;
  String? _error;
  bool _busy = false;
  bool _confirming = false;

  void _changed() => setState(() {});
  bool get _valid =>
      _title.text.trim().isNotEmpty || _content.text.trim().isNotEmpty;
  bool get _dirty =>
      _title.text != (widget.note?.title ?? '') ||
      _content.text != (widget.note?.content ?? '') ||
      _date != widget.note?.date ||
      _categoryId != widget.note?.categoryId ||
      _taskId != widget.note?.linkedTaskId;

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    _contentFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_busy || _confirming) return;
    _confirming = true;
    final discard =
        !_dirty ||
        await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Discard note changes?'),
                content: const Text(
                  'Save your note before closing to keep these changes.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Keep editing'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Discard'),
                  ),
                ],
              ),
            ) ==
            true;
    _confirming = false;
    if (discard && mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    if (_busy || !_valid) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final input = NoteInput(
        title: _title.text,
        content: _content.text,
        date: _date,
        categoryId: _categoryId,
        linkedTaskId: _taskId,
      );
      final repository = ref.read(noteRepositoryProvider);
      final saved = widget.note == null
          ? await repository.create(input)
          : await repository.update(widget.note!.id, input);
      if (mounted) Navigator.pop(context, saved);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error =
            'Couldn’t save your note. Your writing is still here. Try again.';
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
  }

  void _prefix(String prefix) {
    final value = _content.value;
    final start = value.selection.isValid
        ? value.selection.start
        : value.text.length;
    final end = value.selection.isValid ? value.selection.end : start;
    final lineStart = start == 0
        ? 0
        : value.text.lastIndexOf('\n', start - 1) + 1;
    final selected = value.text.substring(lineStart, end);
    final replacement = selected
        .split('\n')
        .map((line) => '$prefix$line')
        .join('\n');
    _content.value = TextEditingValue(
      text: value.text.replaceRange(lineStart, end, replacement),
      selection: TextSelection.collapsed(
        offset: lineStart + replacement.length,
      ),
    );
    _contentFocus.requestFocus();
  }

  Future<void> _category(List<CategoryEntity> categories) => showDialog<void>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: const Text('Note category'),
      children: [
        SimpleDialogOption(
          onPressed: () {
            setState(() => _categoryId = null);
            Navigator.pop(dialogContext);
          },
          child: const Text('None'),
        ),
        if (categories.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('No categories yet. You can save without one.'),
          ),
        for (final category in categories)
          SimpleDialogOption(
            onPressed: () {
              setState(() => _categoryId = category.id);
              Navigator.pop(dialogContext);
            },
            child: Text(category.name),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = DayflowColors.of(context);
    final categories = ref.watch(activeCategoriesProvider);
    final available = categories.asData?.value ?? <CategoryEntity>[];
    final category = available.where((c) => c.id == _categoryId).firstOrNull;
    final linked = _taskId == null
        ? null
        : ref.watch(noteLinkedTaskProvider(_taskId!));
    final task = linked?.asData?.value;
    final taskLabel =
        _selectedTaskTitle ??
        (task == null
            ? 'Linked task unavailable'
            : '${task.title}${task.deletedAt == null ? '' : ' (deleted)'}');
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _close();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final keyboard = MediaQuery.viewInsetsOf(context).bottom;
          return Padding(
            padding: EdgeInsets.only(bottom: keyboard),
            child: SizedBox(
              height: math.max(0, constraints.maxHeight - keyboard) * .96,
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.divider,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 20, 4),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Close note editor',
                            onPressed: _busy ? null : _close,
                            icon: const Icon(LucideIcons.x),
                          ),
                          Expanded(
                            child: Text(
                              widget.note == null ? 'New Note' : 'Edit Note',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _scroll,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: AbsorbPointer(
                          absorbing: _busy,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_error != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      _error!,
                                      style: TextStyle(color: colors.danger),
                                    ),
                                  ),
                                ),
                              TextField(
                                key: const ValueKey('note-title'),
                                controller: _title,
                                autofocus: widget.note == null,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                enabled: !_busy,
                                decoration: const InputDecoration(
                                  labelText: 'Title (optional)',
                                  hintText: 'Give your note a title',
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: [
                                  IconButton(
                                    tooltip: 'Insert bullet list',
                                    onPressed: () => _prefix('• '),
                                    icon: const Icon(
                                      LucideIcons.list,
                                      size: 21,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Insert checklist',
                                    onPressed: () => _prefix('[ ] '),
                                    icon: const Icon(
                                      LucideIcons.squareCheck,
                                      size: 21,
                                    ),
                                  ),
                                ],
                              ),
                              TextField(
                                key: const ValueKey('note-content'),
                                controller: _content,
                                focusNode: _contentFocus,
                                enabled: !_busy,
                                minLines: 7,
                                maxLines: null,
                                keyboardType: TextInputType.multiline,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(height: 1.6),
                                decoration: const InputDecoration(
                                  labelText: 'Note',
                                  hintText: 'Capture an idea, thought or plan…',
                                  alignLabelWithHint: true,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  ActionChip(
                                    avatar: const Icon(
                                      LucideIcons.tag,
                                      size: 16,
                                    ),
                                    label: Text(
                                      _categoryId == null
                                          ? 'Category'
                                          : category?.name ??
                                                'Archived category',
                                    ),
                                    onPressed:
                                        categories.isLoading ||
                                            categories.hasError
                                        ? null
                                        : () => _category(available),
                                  ),
                                  if (categories.hasError)
                                    TextButton(
                                      onPressed: () => ref.invalidate(
                                        activeCategoriesProvider,
                                      ),
                                      child: const Text('Retry categories'),
                                    ),
                                  ActionChip(
                                    key: const ValueKey('note-date'),
                                    avatar: const Icon(
                                      LucideIcons.calendarDays,
                                      size: 16,
                                    ),
                                    label: Text(
                                      _date == null
                                          ? 'Add date'
                                          : dateLabel(context, _date!),
                                    ),
                                    onPressed: () async {
                                      final date = await pickTaskDate(
                                        context,
                                        _date ??
                                            LocalDate.fromDateTime(
                                              ref.read(currentTimeProvider),
                                            ),
                                        helpText: 'Associate a note date',
                                      );
                                      if (date != null && mounted) {
                                        setState(() => _date = date);
                                      }
                                    },
                                  ),
                                  if (_date != null)
                                    IconButton(
                                      tooltip: 'Remove note date',
                                      onPressed: () =>
                                          setState(() => _date = null),
                                      icon: const Icon(LucideIcons.x, size: 17),
                                    ),
                                  ActionChip(
                                    key: const ValueKey('note-link-task'),
                                    avatar: const Icon(
                                      LucideIcons.link,
                                      size: 16,
                                    ),
                                    label: Text(
                                      _taskId == null ? 'Link task' : taskLabel,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    onPressed: () async {
                                      final picked = await pickNoteTask(
                                        context,
                                        _date ??
                                            LocalDate.fromDateTime(
                                              ref.read(currentTimeProvider),
                                            ),
                                      );
                                      if (picked != null && mounted) {
                                        setState(() {
                                          _taskId = picked.id;
                                          _selectedTaskTitle = picked.title;
                                        });
                                      }
                                    },
                                  ),
                                  if (_taskId != null)
                                    IconButton(
                                      tooltip: 'Unlink task',
                                      onPressed: () => setState(() {
                                        _taskId = null;
                                        _selectedTaskTitle = null;
                                      }),
                                      icon: const Icon(
                                        LucideIcons.unlink,
                                        size: 17,
                                      ),
                                    ),
                                ],
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: Text(
                                  'Date, category and task are optional. Tap Save to keep your writing.',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      child: SizedBox(
                        width: double.infinity,
                        child: DayflowButton(
                          label: _busy ? 'Saving…' : 'Save Note',
                          onPressed: _busy || !_valid ? null : _save,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
