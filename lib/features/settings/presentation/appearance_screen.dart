import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../application/settings_providers.dart';
import '../domain/app_preferences.dart';
import 'settings_page.dart';

class AppearanceScreen extends ConsumerStatefulWidget {
  const AppearanceScreen({super.key});
  @override
  ConsumerState<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends ConsumerState<AppearanceScreen> {
  bool _busy = false;
  String? _error;
  Future<void> _set(AppThemePreference mode) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(settingsActionsProvider)
          .update((preferences) => preferences.copyWith(themeMode: mode));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Couldn’t save your appearance. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(preferencesProvider);
    final colors = DayflowColors.of(context);
    return SettingsPage(
      title: 'Appearance',
      child: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(preferencesProvider),
            child: const Text('Retry appearance'),
          ),
        ),
        data: (preferences) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Text(_error!, style: TextStyle(color: colors.danger)),
              ),
            LayoutBuilder(
              builder: (context, constraints) => Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final mode in [
                    AppThemePreference.light,
                    AppThemePreference.dark,
                  ])
                    SizedBox(
                      width: (constraints.maxWidth - 12) / 2,
                      child: Semantics(
                        selected: preferences.themeMode == mode,
                        child: InkWell(
                          key: ValueKey('theme-${mode.name}'),
                          onTap: _busy ? null : () => _set(mode),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: preferences.themeMode == mode
                                    ? colors.purple
                                    : colors.divider,
                                width: preferences.themeMode == mode ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  height: 145,
                                  width: 90,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: mode == AppThemePreference.light
                                        ? const Color(0xFFFFFFFF)
                                        : const Color(0xFF141424),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Container(
                                        height: 28,
                                        decoration: BoxDecoration(
                                          color: colors.lavender.withValues(
                                            alpha: .3,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                      ),
                                      for (var line = 0; line < 4; line++)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 12,
                                          ),
                                          child: Container(
                                            height: 8,
                                            color: colors.lavender.withValues(
                                              alpha: .2,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  mode == AppThemePreference.light
                                      ? 'Light'
                                      : 'Dark',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                SizedBox(
                                  height: 20,
                                  child: preferences.themeMode == mode
                                      ? Icon(
                                          Icons.check_circle_rounded,
                                          color: colors.purple,
                                          size: 20,
                                        )
                                      : null,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SwitchListTile(
              key: const ValueKey('theme-system'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Use system theme'),
              subtitle: const Text('Match your device’s light or dark mode.'),
              value: preferences.themeMode == AppThemePreference.system,
              onChanged: _busy
                  ? null
                  : (enabled) => _set(
                      enabled
                          ? AppThemePreference.system
                          : AppThemePreference.light,
                    ),
            ),
            const Divider(),
            const SizedBox(height: 12),
            Text(
              'DAYFLOW lavender',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Our lavender accent keeps your tasks and notes calm and consistent.',
            ),
            const SizedBox(height: 24),
            Text(
              'Comfortable reading',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'DAYFLOW uses your device’s text size. Change it in Android’s display or accessibility settings.',
            ),
          ],
        ),
      ),
    );
  }
}
