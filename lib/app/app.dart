import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'router/app_router.dart';
import 'theme/app_theme.dart';
import '../features/settings/application/settings_providers.dart';
import '../features/settings/domain/app_preferences.dart';
import '../features/reminders/application/reminder_coordinator.dart';
import '../features/reminders/application/reminder_platform.dart';

class DayflowApp extends ConsumerStatefulWidget {
  const DayflowApp({super.key, this.themeMode});

  final ThemeMode? themeMode;

  @override
  ConsumerState<DayflowApp> createState() => _DayflowAppState();
}

class _DayflowAppState extends ConsumerState<DayflowApp>
    with WidgetsBindingObserver {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  String? _lastReminderError;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(notificationAllowedProvider);
      ref.read(reminderCoordinatorProvider).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(reminderRuntimeProvider);
    ref.listen(reminderSyncProvider, (previous, next) {
      final error = next.asData?.value.error;
      if (error == null) {
        _lastReminderError = null;
        return;
      }
      if (!error.startsWith('Couldn’t') || error == _lastReminderError) return;
      _lastReminderError = error;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _messenger.currentState?.showSnackBar(
          SnackBar(
            content: const Text(
              'Reminders need attention. Your saved tasks are safe.',
            ),
            action: SnackBarAction(
              label: 'Settings',
              onPressed: () =>
                  ref.read(appRouterProvider).go('/settings/reminders'),
            ),
          ),
        );
      });
    });
    final preference = widget.themeMode == null
        ? ref.watch(preferencesProvider).asData?.value.themeMode
        : null;
    final mode =
        widget.themeMode ??
        switch (preference) {
          AppThemePreference.dark => ThemeMode.dark,
          AppThemePreference.system => ThemeMode.system,
          _ => ThemeMode.light,
        };
    return MaterialApp.router(
      scaffoldMessengerKey: _messenger,
      title: 'DAYFLOW',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      darkTheme: buildAppTheme(brightness: Brightness.dark),
      themeMode: mode,
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
