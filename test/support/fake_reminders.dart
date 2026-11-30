import 'package:dayflow/features/reminders/application/reminder_platform.dart';

class FakeReminders implements ReminderPlatform {
  bool granted = false;
  bool failSync = false;
  bool failStatus = false;
  int requests = 0;
  int settingsOpens = 0;
  final syncs = <bool>[];
  Future<ReminderSyncState> Function(bool)? onSync;
  @override
  Future<bool> allowed() async {
    if (failStatus) throw StateError('Injected status failure');
    return granted;
  }

  @override
  Future<bool> requestPermission() async {
    requests++;
    return granted;
  }

  @override
  Future<void> openSettings() async {
    settingsOpens++;
  }

  @override
  Future<String?> timezone() async => 'Asia/Kolkata';
  @override
  Future<ReminderSyncState> sync({bool force = false}) async {
    syncs.add(force);
    if (failSync) throw StateError('Injected sync failure');
    return await onSync?.call(force) ?? ReminderSyncState(allowed: granted);
  }
}
