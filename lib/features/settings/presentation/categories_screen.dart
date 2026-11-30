import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/dayflow_button.dart';
import '../../../database/database_providers.dart';
import '../../tasks/application/task_providers.dart';
import '../domain/category_entity.dart';
import 'category_editor.dart';
import 'settings_page.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});
  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  final _busy = <String>{};
  String? _error;
  Future<void> _restore(String id) async {
    try {
      await ref.read(categoryRepositoryProvider).restore(id);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Couldn’t restore the category. Try again.');
      }
    }
  }

  Future<void> _archive(CategoryEntity category) async {
    if (_busy.contains(category.id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Archive category?'),
        content: const Text(
          'Your tasks and notes will be kept. This category will no longer be offered for new items.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep category'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Archive category'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy.add(category.id);
      _error = null;
    });
    try {
      await ref.read(categoryRepositoryProvider).softDelete(category.id);
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: const Text('Category archived'),
              duration: const Duration(seconds: 8),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => _restore(category.id),
              ),
            ),
          );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Couldn’t archive this category. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy.remove(category.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(activeCategoriesProvider);
    return SettingsPage(
      title: 'Categories',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: SizedBox(
              width: double.infinity,
              child: DayflowButton(
                label: 'New category',
                icon: LucideIcons.plus,
                onPressed: () => showCategoryEditor(context),
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Semantics(liveRegion: true, child: Text(_error!)),
            ),
          Expanded(
            child: state.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(activeCategoriesProvider),
                  child: const Text('Retry categories'),
                ),
              ),
              data: (categories) => categories.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Keep things simple, or create a category for your tasks and notes.',
                      ),
                    )
                  : ListView.builder(
                      itemCount: categories.length,
                      itemBuilder: (context, index) {
                        final category = categories[index];
                        return ListTile(
                          key: ValueKey('category-row-${category.id}'),
                          leading: CircleAvatar(
                            radius: 9,
                            backgroundColor: Color(0xFF000000 | category.color),
                          ),
                          title: Text(category.name),
                          onTap: _busy.contains(category.id)
                              ? null
                              : () => showCategoryEditor(
                                  context,
                                  category: category,
                                ),
                          trailing: IconButton(
                            tooltip: 'Archive ${category.name}',
                            onPressed: _busy.contains(category.id)
                                ? null
                                : () => _archive(category),
                            icon: const Icon(LucideIcons.archive, size: 20),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
