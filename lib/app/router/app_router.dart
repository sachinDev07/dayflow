import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/home/presentation/home_screen.dart';
import '../../features/calendar/presentation/calendar_screen.dart';
import '../../features/notes/presentation/notes_screen.dart';
import '../../features/notes/presentation/note_detail_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/appearance_screen.dart';
import '../../features/settings/presentation/categories_screen.dart';
import '../../features/settings/presentation/settings_info_screen.dart';
import '../../features/reminders/presentation/reminder_settings_screen.dart';
import '../../features/insights/presentation/insights_screen.dart';
import '../shell/app_destination.dart';
import '../shell/app_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppDestination.home.path,
    routes: [
      GoRoute(path: '/', redirect: (context, state) => '/home'),
      ShellRoute(
        builder: (context, state, child) => AppShell(
          destination: AppDestination.fromPath(state.uri.path),
          settingsSection: state.uri.path.startsWith('/settings/'),
          child: child,
        ),
        routes: [
          for (final destination in AppDestination.values)
            GoRoute(
              path: destination.path,
              pageBuilder: (context, state) => NoTransitionPage<void>(
                key: state.pageKey,
                child: switch (destination) {
                  AppDestination.home => const HomeScreen(),
                  AppDestination.calendar => const CalendarScreen(),
                  AppDestination.notes => const NotesScreen(),
                  AppDestination.settings => const SettingsScreen(),
                  AppDestination.insights => const InsightsScreen(),
                },
              ),
            ),
          GoRoute(
            path: '/settings/appearance',
            builder: (context, state) => const AppearanceScreen(),
          ),
          GoRoute(
            path: '/settings/reminders',
            builder: (context, state) => const ReminderSettingsScreen(),
          ),
          GoRoute(
            path: '/settings/categories',
            builder: (context, state) => const CategoriesScreen(),
          ),
          GoRoute(
            path: '/settings/about',
            builder: (context, state) => const SettingsInfoScreen(),
          ),
          GoRoute(
            path: '/settings/privacy',
            builder: (context, state) =>
                const SettingsInfoScreen(privacy: true),
          ),
        ],
      ),
      GoRoute(
        path: '/notes/:noteId',
        builder: (context, state) =>
            NoteDetailScreen(id: state.pathParameters['noteId']!),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
