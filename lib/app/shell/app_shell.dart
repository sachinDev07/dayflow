import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/widgets/dayflow_brand.dart';
import '../../core/widgets/dayflow_launch_reveal.dart';
import '../theme/design_tokens.dart';
import 'app_destination.dart';

class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.destination,
    required this.child,
    this.settingsSection = false,
  });

  final AppDestination destination;
  final Widget child;
  final bool settingsSection;

  @override
  Widget build(BuildContext context) {
    final colors = DayflowColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Back from a top-level destination returns Home; Back on Home exits.
    return PopScope(
      canPop: destination == AppDestination.home || settingsSection,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && destination != AppDestination.home) {
          context.go(
            settingsSection
                ? AppDestination.settings.path
                : AppDestination.home.path,
          );
        }
      },
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? [colors.canvas, colors.canvas, colors.surface]
                  : const [
                      Color(0xFFFCFAFF),
                      Color(0xFFFFFFFF),
                      Color(0xFFFCFAFF),
                    ],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                if (!settingsSection)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      DayflowSpace.page,
                      DayflowSpace.xs,
                      DayflowSpace.md,
                      DayflowSpace.xs,
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: DayflowLaunchReveal(child: DayflowBrand()),
                        ),
                        if (destination == AppDestination.home ||
                            destination == AppDestination.calendar ||
                            destination == AppDestination.notes ||
                            destination == AppDestination.insights)
                          IconButton(
                            tooltip: 'Reminder settings',
                            onPressed: () => context.go('/settings/reminders'),
                            icon: const Icon(LucideIcons.bell, size: 23),
                          ),
                        if (destination != AppDestination.settings)
                          IconButton(
                            tooltip: 'Open settings',
                            onPressed: () =>
                                context.go(AppDestination.settings.path),
                            icon: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: colors.accentSurface,
                                border: Border.all(color: colors.divider),
                              ),
                              child: Icon(
                                LucideIcons.userRound,
                                size: 21,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  child: Material(color: Colors.transparent, child: child),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.canvas,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: DayflowColors.of(context).divider),
            ),
          ),
          child: NavigationBar(
            animationDuration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : DayflowMotion.interaction,
            selectedIndex: destination.index,
            onDestinationSelected: (index) {
              final next = AppDestination.values[index];
              if (next != destination) {
                context.go(next.path);
              }
            },
            destinations: [
              for (final item in AppDestination.values)
                NavigationDestination(
                  key: ValueKey(item.path),
                  icon: Icon(item.icon),
                  selectedIcon: item == AppDestination.home
                      ? Icon(Icons.home_rounded, size: 27)
                      : item == AppDestination.calendar
                      ? Icon(Icons.calendar_month_rounded, size: 26)
                      : item == AppDestination.notes
                      ? Icon(Icons.sticky_note_2_rounded, size: 26)
                      : item == AppDestination.settings
                      ? Icon(Icons.settings_rounded, size: 26)
                      : Icon(item.selectedIcon),
                  label: item.label,
                  tooltip: item.label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
