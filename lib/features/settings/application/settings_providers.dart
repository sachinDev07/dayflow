import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/database_providers.dart';
import '../domain/app_preferences.dart';
import '../domain/settings_repository.dart';

final preferencesProvider = StreamProvider<AppPreferences>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(),
);

final settingsActionsProvider = Provider<SettingsActions>(
  (ref) => SettingsActions(ref.watch(settingsRepositoryProvider)),
);

/// Serialize UI patches and read the latest settings before each write, so a
/// theme change cannot overwrite a concurrent reminder preference change.
class SettingsActions {
  SettingsActions(this.repository);
  final SettingsRepository repository;
  Future<void> _tail = Future.value();

  Future<AppPreferences> update(
    AppPreferences Function(AppPreferences) change,
  ) {
    final result = _tail.then(
      (_) async => repository.write(change(await repository.read())),
    );
    _tail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return result;
  }
}
