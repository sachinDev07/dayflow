import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../database/database_providers.dart';
import '../domain/category_entity.dart';

Future<CategoryEntity?> showCategoryEditor(
  BuildContext context, {
  CategoryEntity? category,
}) => showDialog<CategoryEntity>(
  context: context,
  barrierDismissible: false,
  builder: (context) => _CategoryEditor(category: category),
);

class _CategoryEditor extends ConsumerStatefulWidget {
  const _CategoryEditor({this.category});
  final CategoryEntity? category;
  @override
  ConsumerState<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends ConsumerState<_CategoryEditor> {
  late final _name = TextEditingController(text: widget.category?.name ?? '')
    ..addListener(_changed);
  late int _color = widget.category?.color ?? 0x7C5CFF;
  bool _busy = false;
  bool _confirming = false;
  String? _error;
  void _changed() => setState(() {});
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_busy || _confirming) return;
    final dirty =
        _name.text != (widget.category?.name ?? '') ||
        _color != (widget.category?.color ?? 0x7C5CFF);
    _confirming = true;
    final discard =
        !dirty ||
        await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Discard category changes?'),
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
    if (_busy || _name.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = ref.read(categoryRepositoryProvider);
      final input = CategoryInput(name: _name.text, color: _color);
      final result = widget.category == null
          ? await repository.create(input)
          : await repository.update(widget.category!.id, input);
      if (mounted) Navigator.pop(context, result);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Couldn’t save this category. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = <int, String>{
      0x7C5CFF: 'Lavender',
      0x438BE3: 'Blue',
      0x2A9D67: 'Green',
      0xCB5088: 'Pink',
      0xC48730: 'Amber',
      0x72758A: 'Slate',
    };
    if (!colors.containsKey(_color)) colors[_color] = 'Current color';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _close();
      },
      child: AlertDialog(
        title: Text(widget.category == null ? 'New category' : 'Edit category'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_error != null)
                Semantics(liveRegion: true, child: Text(_error!)),
              TextField(
                key: const ValueKey('category-name'),
                controller: _name,
                autofocus: true,
                enabled: !_busy,
                decoration: const InputDecoration(labelText: 'Category name'),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in colors.entries)
                    ChoiceChip(
                      key: ValueKey('category-color-${entry.key}'),
                      label: Text(entry.value),
                      avatar: CircleAvatar(
                        radius: 7,
                        backgroundColor: Color(0xFF000000 | entry.key),
                      ),
                      selected: _color == entry.key,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _color = entry.key),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : _close,
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: _busy || _name.text.trim().isEmpty ? null : _save,
            child: Text(_busy ? 'Saving…' : 'Save category'),
          ),
        ],
      ),
    );
  }
}
