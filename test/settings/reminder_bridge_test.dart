import 'package:dayflow/features/reminders/application/reminder_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Reminder platform transport separates checking permission from requesting it', () async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(AndroidReminderPlatform.channel, (
      call,
    ) async {
      calls.add(call);
      return switch (call.method) {
        'status' => false,
        'requestPermission' => true,
        'timezone' => 'Asia/Kolkata',
        'sync' => {'scheduled': 2, 'enabled': true, 'allowed': true},
        _ => null,
      };
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        AndroidReminderPlatform.channel,
        null,
      ),
    );
    const platform = AndroidReminderPlatform();
    expect(await platform.allowed(), isFalse);
    expect(calls.map((c) => c.method), ['status']);
    expect(await platform.requestPermission(), isTrue);
    expect(await platform.timezone(), 'Asia/Kolkata');
    final synced = await platform.sync(force: true);
    expect(synced.scheduled, 2);
    expect(synced.enabled, isTrue);
    expect(calls.last.arguments, {'force': true});
    await platform.openSettings();
    expect(calls.last.method, 'openSettings');
    messenger.setMockMethodCallHandler(
      AndroidReminderPlatform.channel,
      (_) async => throw PlatformException(code: 'sync_failed'),
    );
    await expectLater(platform.sync(), throwsA(isA<PlatformException>()));
  });
}
