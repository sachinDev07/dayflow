# M5: Calendar

Completed 26 November 2026 (Asia/Calcutta), on M4 commit `716bf46` plus the user's approved Home/theme revision. The approved product specification and all design reference assets remain unchanged.

## Scope and design

The Calendar destination now follows `design-preferences/03_dayflow_calendar_screen_design.png`: compact Calendar heading, month navigation, Monday-first calendar, lavender selected date, small activity indicators, selected-day task list, and Quick Add. It uses the approved Home typography, gradients, surfaces, task rows, completed checks, and five-destination navigation. It has no second dashboard or fabricated sample statistics.

The month title opens a date picker for longer jumps. Previous/next arrows preserve the selected day number where possible and clamp it to the new month's final day; January 31 becomes February 28 in a non-leap year. Selecting an adjacent-month cell opens that month. Today returns to the current date and follows midnight/foreground date changes. Explicitly selected dates remain selected while the screen is open. Top-level navigation retains the existing route-replacement behavior.

The Gregorian date range is years 1–9999. Months have four, five, or six complete Monday-first weeks. Cells beyond the supported year range remain blank, and impossible month navigation is disabled. Date-only values stay `LocalDate`/`YYYY-MM-DD`; they are not converted to timestamp instants.

## Architecture and data

- `CalendarMonth` is a pure domain value for month arithmetic and grid dates. No calendar package is introduced.
- `CalendarRepository` exposes a reactive, read-only visible-range summary. Its SQLite implementation delegates SQL to `CalendarDao`.
- One parameterized SQLite statement aggregates task and note counts by date across both tables. It reads only the visible grid range (at most 42 dates), rather than loading all note content or querying each calendar cell separately. Existing date indexes support range filtering.
- Drift watches both tables, so creates, date changes, soft deletions, and restores update the markers. Completed active tasks still count as tasks. Deleted records and undated notes are excluded. A note's own date determines its marker; linking an undated note to a task does not assign it that task's date.
- Tasks use a purple circular marker; notes use a teal diamond. The legend and accessible date descriptions distinguish both kinds without relying on color alone. Each cell shows at most one marker of each kind regardless of record count. Loading/error states do not claim that unknown activity counts are zero.
- The selected day's tasks reuse the existing date-stream provider and repository order (pending before completed). Task counts include both statuses. Rows retain real priority, category, completion time, and stored reminder metadata. Actual dated-note counts can appear beneath the selected date; note creation/editing remains M6.
- Calendar and Home share the task editor, delete/undo feedback, gradient floating action, and illustrated task empty state. Calendar passes its selected date directly to the shared editor. Task IDs, creation metadata, and existing reminder values remain repository-owned and preserved.

There are no table, schema version, migration snapshot, generated database, native Android configuration, or dependency changes. The database remains schema version 1. The new DAO is a small read-only query class; it does not need generated table accessors. No Kotlin database writer or platform permission is introduced.

## States and accessibility

The monthly grid stays navigable while activity indicators load or fail. Indicator reads and selected-day task reads have independent Retry actions. Quick Add remains available for empty/error states; failed writes and unsaved drafts use the existing M4 editor behavior. Delete confirmation and Undo restore the original task, and marker counts update from SQLite.

The grid gives each valid date a semantic label with its full date, Today/selected state, and actual task/note counts when available. Large text increases row height, uses compact weekday initials, and retains full accessible names. Task content scrolls in one lazy list; 110 selected-day tasks are exercised in tests. Reduced-motion preferences skip selection transitions.

## Verification and previews

New tests cover leap rules, month/year boundaries, leading/trailing cells, calendar limits, real SQLite aggregates, reactive task/note moves and deletion/restore, selected-date task creation, shared Home/Calendar data, completion/reopening, edit/delete/undo, arbitrary date jumps, independent error recovery, midnight/resume behavior, dark/empty states, 200% text, and lazy rendering with 110 tasks.

```powershell
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
flutter test --concurrency=1
flutter build apk --debug
```

Actual Flutter review renders use isolated test databases and test-only records:

```powershell
flutter test test/calendar --concurrency=1 --dart-define=DAYFLOW_EXPORT_PREVIEWS=true
```

Outputs are ignored local artifacts in `build/ui-review/`: `calendar-light.png`, `calendar-dark-empty.png`, and `calendar-large-text.png`. They do not seed application databases. These renders were visually reviewed against the Calendar reference.

Verification on 26 November 2026: all **60 tests passed** (43 existing checks plus 17 M5 checks), static analysis found no issues, and formatting checked 83 Dart files. A fallback-font overflow found at 200% text during regression testing was corrected before the final run. The Android debug build succeeded, preserving the DAYFLOW label, `com.dayflow.dayflow`, minimum API 24, and target API 36. The installable copy is `build/dayflow-m5-calendar-debug.apk`.

Installed-app checks passed on the Android 16/API 36 `DAYFLOW_API_36` emulator at 720×1600 and density 280: Calendar navigation and selected-tab state, November-to-December navigation, Today, selecting November 27, Quick Add with that date, the live task marker/count, and seeing the same task on November 27 in Home while November 26 remained empty. Calendar completion, reopening, delete confirmation, and Undo also passed. The single temporary verification task was soft-deleted afterward; no application data was cleared. Dated-note indicators were verified against real SQLite in automated tests; note editing remains M6.

Android Back returned from Calendar to Home. No Flutter exceptions, layout overflows, or fatal Android runtime exceptions appeared in the checked logs. Local Android captures include `build/m5-calendar-device.png`, `build/m5-calendar-created.png`, `build/m5-calendar-quick-add-filled.png`, `build/m5-home-shared-task.png`, and `build/m5-calendar-final.png`. The emulator displayed a System UI timeout before interaction; choosing Wait restored responsiveness. This is limited emulator coverage, not a physical-device or release-performance assessment.

M6 is next: Notes list/search, pinning, create/edit/detail, and optional date/task associations.
