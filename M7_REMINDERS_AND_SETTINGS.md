# M7: Reminders and Settings

Completed 30 November 2026 (Asia/Calcutta) on the working tree based on `1cbd1b8`. Implements M7 only; Insights and the floating companion remain later milestones. The approved product brief and design assets are unchanged.

## Scope and design

Settings follows `design-preferences/06_dayflow_settings_screen_design.png` and the accepted Home/Calendar/Notes theme: compact headings, lavender surfaces, quiet icon rows, rounded cards and purple selection. Appearance has actual Light/Dark previews and a persisted System option. Settings sections retain the five-destination navigation, with Back returning to Settings before Home. Device text scaling remains authoritative.

Settings includes task reminders, appearance, category management, app information, open-source licenses and an in-app privacy explanation. No account is required. Floating Companion and Backup & Sync open explicit availability explanations, with no working-looking enable switches or cloud claims. Accent customization, profile accounts, daily/motivational notification campaigns and overlay settings are not introduced.

Categories can be created, renamed, recolored and archived. Archive requires confirmation and offers eight seconds of Undo. Tasks and notes keep their IDs and category references; new entries no longer offer an archived category. Existing archived references can be retained or explicitly removed in their editors. No categories are fabricated or seeded.

## Preferences and data ownership

Existing schema-v1 app settings, category repositories and the task reminder columns are reused. There are no new tables, dependencies, migration snapshots or generated database changes. Riverpod supplies reactive preferences, category lists, permission status and reminder health. Serialized settings patches read the latest preferences before writing, preventing a theme change from overwriting a concurrent reminder toggle or future companion preferences.

Drift remains the only schema owner and database writer. Kotlin opens `File(context.filesDir, "dayflow.sqlite")` read-only, requires schema version 1 and queries the actual task/settings records. It never uses `context.getDatabasePath()`, creates a second task store, migrates the schema or writes completion state. M9 still needs its independent native write/concurrency proof before building the overlay.

## Reminder behavior

The shared task editor offers optional reminder date/time selection under More options, including removal and unsaved-change protection. New/changed reminder times must be in the future; an unchanged expired reminder does not prevent an unrelated task edit. Notes and task scheduled dates remain date-only values.

A reminder is a one-off UTC instant. The native IANA timezone ID records where it was selected, while the displayed time follows the device's local timezone. Travel does not move the saved instant. Changing a task's scheduled date does not move its reminder. A local time normalized across a skipped clock-change interval is rejected rather than silently shifted; repeated local times use the platform's date/time resolution. Reminders can be saved while notifications are off, with clear feedback and an explicit enable action.

Native `AlarmManager.setAndAllowWhileIdle(RTC_WAKEUP, ...)` supplies **inexact** alarms without a continuous service, polling, WorkManager dependency or exact-alarm permission. Android may delay delivery, including an hour or longer under battery restrictions; the UI explains this. It is not an alarm-clock guarantee. This follows [Android's alarm guidance](https://developer.android.com/develop/background-work/services/alarms).

One serialized coordinator reconciles after committed task/settings updates, initial database opening and app resume. Notification/alarm identity uses task UUIDs in PendingIntent data and notification tags, avoiding hash-ID collisions. Completion, deletion, reminder removal and global disabling cancel registrations and posted notifications. Reopening/Undo restores future reminders. Stable registrations are preserved on ordinary writes rather than repeatedly moving their delivery window.

Native registration metadata contains IDs/timestamps only, not duplicate task content. Immediately before delivery, the receiver re-reads the canonical task/settings, checks permission, completion/deletion and the expected reminder instant, and suppresses stale or duplicate delivery. The notification contains the current task title, uses private lock-screen visibility, and opens DAYFLOW. It does not claim that tapping opens an individual task.

`BOOT_COMPLETED`, package replacement, clock and timezone changes re-register future reminders. No direct-boot access is attempted. Android force-stop restrictions still apply; opening DAYFLOW restores future registrations, while missed past times are not replayed. An unchanged overdue inexact alarm can still arrive late. OS/OEM delivery, device shutdown and permission restrictions cannot be bypassed.

## Permissions and failures

Only `POST_NOTIFICATIONS` and `RECEIVE_BOOT_COMPLETED` are added. No exact-alarm, overlay, accessibility, foreground-service or storage permission is added. Runtime permission is requested only after the user chooses to enable reminders and confirms the explanation. Status checks do not prompt. Denial leaves reminders disabled; the UI links to Android notification/channel settings. Returning from those settings refreshes status and registrations. This follows [Android notification permission](https://developer.android.com/develop/ui/compose/notifications/notification-permission) and [channel behavior](https://developer.android.com/develop/ui/compose/notifications/channels).

Task data stays saved if native synchronization fails. Reminder health/retry is visible in Settings, and an app-level message directs users there for a scheduling failure. Native read failures suppress unverified notifications instead of notifying from stale payloads. Category/preference writes keep their previous stored values on failure and allow retry. The native channel stays behind an injectable Dart service; widgets do not execute SQL or Android API calls.

## Verification

The final full regression run passed all **88 tests** (including 12 M7 cases). Static analysis reported no issues, Dart formatting covered 110 files, and the final Android debug APK built successfully. These checks and the final artifact include the header-bell navigation correction.

The checks cover persisted Light/Dark/System appearance, Back navigation from pushed and directly opened sections, preference-write recovery, category create/edit/archive/Undo with preserved associations, explicit permission denial/retry, reminder editing/removal and date independence, committed versus rolled-back database changes, synchronization retry, and 320×568 layouts at 200% text with a keyboard. Home, Calendar and Notes regression tests also passed.

Installable artifact: `build/dayflow-m7-reminders-settings-debug.apk`. APK inspection confirms `com.dayflow.dayflow`, DAYFLOW, minSdk 24 and targetSdk 36. The only newly added Android permissions are notifications and boot recovery; the debug build retains its existing Internet permission. No exact-alarm or overlay access is requested.

Android 16/API 36 emulator checks verified:

- The regular launch does not request notification permission. The in-app explanation precedes the Android dialog; denial keeps reminders off, and retry/grant enables them.
- Dark appearance persists after force-stop/relaunch. Settings and the shared task editor use the actual private SQLite database.
- Saving a future reminder registers an inexact `RTC_WAKEUP` alarm. Completing the task removes its active alarm; reopening restores it. Alarm cancellation history remains visible in `dumpsys alarm` and is not an active registration.
- Force-stop removes the alarm; launching DAYFLOW registers it again. Changing to UTC preserves the saved epoch; the original Asia/Calcutta timezone was restored.
- A fresh emulator boot restored the future alarm **before launching the Flutter activity**. Android's broadcast queue delayed recovery while the launcher was unresponsive. An earlier warm-reboot attempt suffered an Android system-process crash before dispatch; this is retained as failed environment coverage rather than a passing reboot result.
- Advancing only the emulator clock beyond the inexact window delivered a real notification with the canonical task title, `PRIVATE` visibility, task UUID identity and a persisted fired marker. The clock and automatic time setting were restored. This accelerated check establishes delivery integration, not normal-world delay, Doze reliability or OEM battery behavior.
- Turning reminders off through the app removed the posted notification and emptied registration metadata. The uniquely created task was soft-deleted afterward; Light appearance, reminders off and the original ungranted notification permission/flags were restored. No existing task/note/category was removed or edited.

Successful runtime checks use the existing 720×1600 AVD with SwiftShader, Vulkan disabled and temporary software-rendering/Impeller-off activity launch flags. The fresh boot used four virtual CPUs after host/emulator instability with two. Neither the APK rendering configuration nor the persisted AVD definition was changed. The native reminder code was unchanged after these checks; a final Flutter correction connects the header bell directly to Reminders, with navigation/permission coverage in the widget suite. Logs and captures are retained in ignored `build/m7-*` files, including `m7-settings-final-device.png`, `m7-notification-device.png` and the native alarm/notification dumps.

```powershell
dart format --output=none --set-exit-if-changed lib test tool
flutter test --concurrency=1
flutter analyze
flutter build apk --debug
```

Actual Flutter review renders are exported with isolated test data:

```powershell
flutter test test/settings --concurrency=1 --dart-define=DAYFLOW_EXPORT_PREVIEWS=true
```

Outputs in ignored `build/ui-review/` include `settings-light.png`, `appearance-light.png` and `appearance-dark.png`. No test data is seeded into production databases. Physical-device coverage, release performance, final published privacy wording and broader Android/OEM testing remain M10.

Next milestone: M8 Insights, using real saved task history.
