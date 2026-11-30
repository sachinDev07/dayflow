import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/home/presentation/home_screen.dart';
import '../../features/calendar/presentation/calendar_screen.dart';
import '../../features/notes/presentation/notes_screen.dart';
import '../../features/notes/presentation/note_detail_screen.dart';
import '../shell/app_destination.dart';
import '../shell/app_shell.dart';
import '../shell/destination_placeholder.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppDestination.home.path,
    routes: [
      GoRoute(path: '/', redirect: (context, state) => '/home'),
      ShellRoute(
        builder: (context, state, child) => AppShell(
          destination: AppDestination.fromPath(state.uri.path),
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
                  _ => DestinationPlaceholder(destination: destination),
                },
              ),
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
