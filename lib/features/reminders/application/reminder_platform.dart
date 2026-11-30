import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ReminderSyncState {
  const ReminderSyncState({
    this.scheduled = 0,
    this.allowed = false,
    this.enabled = false,
    this.error,
  });
  final int scheduled;
  final bool allowed;
  final bool enabled;
  final String? error;
}

abstract interface class ReminderPlatform {
  Future<bool> allowed();
  Future<bool> requestPermission();
  Future<void> openSettings();
  Future<String?> timezone();
  Future<ReminderSyncState> sync({bool force = false});
}

final reminderPlatformProvider = Provider<ReminderPlatform>(
  (ref) => const AndroidReminderPlatform(),
);
final notificationAllowedProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(reminderPlatformProvider).allowed(),
);

final class AndroidReminderPlatform implements ReminderPlatform {
  const AndroidReminderPlatform();
  static const channel = MethodChannel('com.dayflow.dayflow/reminders');
  @override
  Future<bool> allowed() async =>
      await channel.invokeMethod<bool>('status') ?? false;
  @override
  Future<bool> requestPermission() async =>
      await channel.invokeMethod<bool>('requestPermission') ?? false;
  @override
  Future<void> openSettings() => channel.invokeMethod<void>('openSettings');
  @override
  Future<String?> timezone() => channel.invokeMethod<String>('timezone');
  @override
  Future<ReminderSyncState> sync({bool force = false}) async {
    final result = await channel.invokeMapMethod<String, dynamic>('sync', {
      'force': force,
    });
    if (result == null) throw StateError('No reminder status');
    return ReminderSyncState(
      scheduled: result['scheduled'] as int,
      allowed: result['allowed'] as bool,
      enabled: result['enabled'] as bool,
    );
  }
}
