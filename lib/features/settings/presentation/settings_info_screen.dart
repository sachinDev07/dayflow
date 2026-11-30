import 'package:material_ui/material_ui.dart';

import 'settings_page.dart';

class SettingsInfoScreen extends StatelessWidget {
  const SettingsInfoScreen({super.key, this.privacy = false});
  final bool privacy;
  @override
  Widget build(BuildContext context) => SettingsPage(
    title: privacy ? 'Privacy' : 'About DAYFLOW',
    child: ListView(
      padding: const EdgeInsets.all(24),
      children: privacy
          ? [
              Text(
                'Your day stays yours',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              const Text(
                'DAYFLOW saves your tasks, notes, categories and preferences in private local app storage. You don’t need an account. No app analytics or advertising services are configured.',
              ),
              const SizedBox(height: 20),
              const Text(
                'Notifications are optional. If you enable reminders, Android receives the task title needed to show your alert. Task text is hidden on the lock screen where Android privacy settings support it.',
              ),
              const SizedBox(height: 20),
              const Text(
                'Sharing a note opens Android’s share sheet with that note’s title and content. You choose the destination; its privacy policy applies after sharing.',
              ),
              const SizedBox(height: 20),
              const Text(
                'Cloud backup and sync are not provided by DAYFLOW in this version. Device backup and transfer behavior is controlled by Android and your device settings. Removing app data or uninstalling can remove locally stored information.',
              ),
            ]
          : [
              Text(
                'DAYFLOW',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              const Text('Your day. Your pace. Your progress.'),
              const SizedBox(height: 24),
              const Text(
                'Version ${String.fromEnvironment('FLUTTER_BUILD_NAME', defaultValue: '1.0.0')}',
              ),
              const SizedBox(height: 16),
              const Text(
                'A calm, offline-first space for your tasks and notes. No account required.',
              ),
              const SizedBox(height: 24),
              TextButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: 'DAYFLOW',
                ),
                child: const Text('Open-source licenses'),
              ),
            ],
    ),
  );
}
