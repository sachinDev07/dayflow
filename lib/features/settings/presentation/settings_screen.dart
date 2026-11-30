import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../application/settings_providers.dart';
import '../domain/app_preferences.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(preferencesProvider);
    final mode = preferences.asData?.value.themeMode;
    final colors = DayflowColors.of(context);
    Widget row(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback action,
    ) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: .8),
        border: Border.all(color: colors.divider.withValues(alpha: .7)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 5,
          ),
          leading: Icon(icon, color: colors.purple, size: 24),
          title: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontSize: 12),
          ),
          trailing: const Icon(LucideIcons.chevronRight, size: 18),
          onTap: action,
        ),
      ),
    );
    void future(String title, String body) => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
          children: [
            Text(
              'Settings',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text('Personalize your DAYFLOW experience.'),
            const SizedBox(height: 22),
            if (preferences.hasError)
              TextButton(
                onPressed: () => ref.invalidate(preferencesProvider),
                child: const Text('Couldn’t load preferences. Retry'),
              ),
            row(
              LucideIcons.userRound,
              'Your data',
              'Offline. No account required.',
              () => context.push('/settings/privacy'),
            ),
            row(LucideIcons.palette, 'Appearance', switch (mode) {
              AppThemePreference.dark => 'Dark theme',
              AppThemePreference.system => 'Follow system theme',
              _ => 'Light theme',
            }, () => context.push('/settings/appearance')),
            row(
              LucideIcons.bell,
              'Reminders',
              'Task alerts and notification settings',
              () => context.push('/settings/reminders'),
            ),
            row(
              LucideIcons.layers,
              'Categories',
              'Organize your tasks and notes',
              () => context.push('/settings/categories'),
            ),
            row(
              LucideIcons.layoutGrid,
              'Floating Companion',
              'Coming in a later update',
              () => future(
                'Floating Companion',
                'The optional floating companion is not available yet. Your tasks and notes already work in DAYFLOW.',
              ),
            ),
            row(
              LucideIcons.cloud,
              'Backup & Sync',
              'Not available yet',
              () => future(
                'Backup & Sync',
                'Cloud backup and multi-device sync are not available in this version.',
              ),
            ),
            row(
              LucideIcons.info,
              'About DAYFLOW',
              'Version, licenses and app information',
              () => context.push('/settings/about'),
            ),
            row(
              LucideIcons.shieldCheck,
              'Privacy',
              'How DAYFLOW handles your data',
              () => context.push('/settings/privacy'),
            ),
          ],
        ),
      ),
    );
  }
}
