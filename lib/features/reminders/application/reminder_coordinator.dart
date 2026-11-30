import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/daos/reminder_change_dao.dart';
import '../../../database/database_providers.dart';
import 'reminder_platform.dart';

final reminderCoordinatorProvider = Provider<ReminderCoordinator>((ref) {
  final coordinator = ReminderCoordinator(
    ref.watch(reminderPlatformProvider),
    () => ReminderChangeDao(ref.read(appDatabaseProvider)).watchChanges(),
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
});

final reminderRuntimeProvider = Provider<void>((ref) {
  unawaited(ref.watch(reminderCoordinatorProvider).start());
});

final reminderSyncProvider = StreamProvider<ReminderSyncState>(
  (ref) => ref.watch(reminderCoordinatorProvider).watch(),
);

/// A single queue reconciles registrations after committed task/settings writes.
/// Failures remain visible in Settings and can be retried without changing data.
class ReminderCoordinator {
  ReminderCoordinator(this.platform, this.changes);
  final ReminderPlatform platform;
  final Stream<void> Function() changes;
  final _states = StreamController<ReminderSyncState>.broadcast();
  StreamSubscription<void>? _subscription;
  ReminderSyncState _state = const ReminderSyncState();
  Future<void> _tail = Future.value();
  bool _closed = false;
  bool _started = false;

  Stream<ReminderSyncState> watch() => Stream.multi((controller) {
    final subscription = _states.stream.listen(
      controller.add,
      onError: controller.addError,
      onDone: controller.close,
    );
    controller.add(_state);
    controller.onCancel = subscription.cancel;
  });

  void _emit(ReminderSyncState state) {
    if (!_closed) {
      _state = state;
      _states.add(state);
    }
  }

  Future<void> start() async {
    if (_started || _closed) return;
    _started = true;
    try {
      await platform
          .allowed(); // No prompt, and no DB access on unsupported platforms.
      if (_closed) return;
      var initial = true;
      _subscription = changes().listen(
        (_) {
          unawaited(refresh(force: initial));
          initial = false;
        },
        onError: (Object error, StackTrace stack) {
          _started = false;
          unawaited(_subscription?.cancel());
          _subscription = null;
          _emit(
            const ReminderSyncState(
              error: 'Couldn’t read reminder changes. Tap Retry to try again.',
            ),
          );
        },
      );
    } on MissingPluginException {
      _started = false;
      _emit(
        const ReminderSyncState(
          error: 'Reminders are available in the Android app.',
        ),
      );
    } catch (_) {
      _started = false;
      _emit(
        const ReminderSyncState(
          error: 'Couldn’t start reminders. Tap Retry to try again.',
        ),
      );
    }
  }

  Future<void> refresh({bool force = true}) {
    final operation = _tail.then((_) async {
      if (_closed) return;
      if (!_started) await start();
      if (_closed || !_started) return;
      try {
        _emit(await platform.sync(force: force));
      } catch (_) {
        _emit(
          const ReminderSyncState(
            error: 'Couldn’t refresh reminders. Tap Retry to try again.',
          ),
        );
      }
    });
    _tail = operation;
    return operation;
  }

  void dispose() {
    _closed = true;
    unawaited(_subscription?.cancel());
    unawaited(_states.close());
  }
}
