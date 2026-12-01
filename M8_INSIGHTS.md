# M8: Insights

Completed 1 December 2026 (Asia/Calcutta) in the working tree based on `5874031`, the committed M7 baseline. Implements M8 only. The approved brief, supplied artwork, schema v1, dependency lockfile and Android permissions remain unchanged.

## Scope and visual direction

Insights replaces the final navigation placeholder. The existing DAYFLOW shell, typography, lavender palette, theme preference and navigation remain shared. The layout follows `design-preferences/05_dayflow_insights_screen_design.png`: a Day/Week/Month selector, restrained daily progress and small counters, weekly summary and completion line, monthly category distribution and completion trend, then useful highlights. The bell opens the existing Reminders section.

The reference's Year tab and streak are intentionally omitted: M8 specifies daily/weekly/monthly views and makes streaks optional. Active-day counts describe the visible period without creating an all-time streak claim. Empty periods show a useful route back to Home. Sparse activity shows actual available values with a small-sample explanation. No statistics, categories, improvements or chart points are seeded into the real app.

Flutter painting draws the small fixed bar, line and donut charts. Widget labels, selectable graph values and a readable data sheet provide the values independently of the painting. These charts need no additional dependency. Days with no denominator and future dates are gaps, not invented zero-percent results. Controls have semantic labels and adequate touch targets; large text uses wrapping controls, a vertical summary and horizontally scrollable charts when needed.

## Metric contract

- **Scheduled progress / pending / planned:** current non-deleted tasks grouped by `scheduled_date`, through the selected day or today. Completion is `is_completed`. Overall percentage is completed scheduled tasks divided by scheduled tasks; no tasks means no percentage.
- **Finished / active days / activity bars / categories:** currently completed, non-deleted tasks grouped by their actual `completed_at` instant in the device's current timezone. A late completion belongs to its completion day. Finishing an upcoming task counts as activity immediately without bringing that future scheduled date into today's progress.
- **Average completion:** arithmetic mean of each observed day's scheduled completion percentage. Days with no scheduled tasks are excluded. This differs deliberately from overall weighted progress.
- **Week:** Monday through Sunday. Day's activity chart shows the containing week. Month's activity buckets are days 1–7, 8–14, 15–21, 22–28 and the remaining days.
- **Categories:** shares of finished task counts, using current names/assignments; no duration or time-spent claims. Uncategorized tasks have their own slice. Archived categories retain their labels and references. Legends show at most five leading categories plus an aggregate when necessary; the data sheet retains every category. Displayed percentages are rounded; donut angles use exact fractions.
- **Highlights:** highest actual completion count, with ties acknowledged and at least two active days before describing a pattern. Day's pattern uses its visible week. Pending-work copy is calm and offers Calendar access. No pressure, lifetime-streak claim or unsupported productivity judgment is generated.
- **Comparisons:** matching complete calendar days in the previous day/week/month; exclude the unfinished current day and clamp mismatched month lengths. For example, March 1–28 can be compared with February 1–28. The exact compared ranges are shown. No earlier activity means no improvement claim; absolute counts avoid fabricated percentages on a zero baseline.

The schema stores current task state, not completion events or historical category assignments. Moving, reopening, deleting or recategorizing tasks can revise older results; reopening clears the completion instant. Insights explains this in its information dialog. Changing timezone may regroup activity dates, while scheduled dates retain their calendar values. This does not claim to reconstruct what the database looked like at a past instant.

## Architecture and query behavior

Feature-specific immutable ranges and reports own the calculations. A repository abstracts one read-only Drift DAO; Riverpod owns reactive reads. Widgets do not execute SQL, Android APIs or write counters. Existing task/category commits refresh results automatically. Today follows the shared injectable clock across midnight and resume; explicitly selected history stays selected. The date picker and forward arrows cannot select future periods.

The DAO uses one parameterized `UNION ALL` statement for scheduled-day aggregates and completion-day/category aggregates, yielding one SQLite snapshot. Dart supplies adjacent local midnights as UTC boundaries, independently for every date; no local 24-hour assumption or SQLite `localtime` dependence is used. Completion activity is limited through the current calendar day, using tomorrow's midnight as the exclusive upper bound. A cached clock instant must not delay new completions within that minute. This is a current-state calendar view, not an as-of-instant reconstruction. The request spans at most the current and previous month (62 days), plus the containing week for Day views. Query results contain counts and category metadata, not task titles or descriptions.

The existing scheduled-date index supports schedule queries. Schema v1 has no completion-time index, so the activity branch scans tasks before filtering/aggregating; no silent schema/index changes are made. Tests exercise 3,000 completions aggregated to two result rows. Larger histories still need M10 profiling before deciding whether a schema migration and completion index are warranted. Native reminder schema compatibility is preserved.

## Verification

The 18 M8 checks pass: range/year/leap boundaries, matching comparison windows, weighted versus average rates, empty/sparse states, real SQLite activity versus schedule semantics, soft deletion/restoration/reopening, moving tasks, category rename/archive, rollback, UTC offsets, 23/25-hour days, same-minute completion freshness, exclusion of future dates, bounded aggregation, Home-to-Insights updates, failed reads/retry, loading, date picker, midnight/resume, dark/light layouts and 320×568 at 200% text with long categories.

Actual Flutter review renders use isolated SQLite test fixtures:

```powershell
flutter --no-version-check test test/insights --concurrency=1 --dart-define=DAYFLOW_EXPORT_PREVIEWS=true
```

Outputs: `build/ui-review/insights-day-light.png`, `insights-week-light.png`, `insights-month-light.png`, `insights-month-dark.png`. They are review artifacts, not production sample data.

Final checks: all **106 tests passed**, static analysis reported no issues, formatting covered 123 Dart files, and the final Android debug APK built successfully. The installable artifact is `build/dayflow-m8-insights-debug.apk`. APK inspection confirms DAYFLOW / `com.dayflow.dayflow`, minSdk 24 and targetSdk 36, with the existing M7 permissions unchanged.

Android 16/API 36 runtime checks verified the genuine empty state, creation of the unique `M8Check1201` task through Home, completion reflected in all three Insights views, readable chart data, persistence after force-stop/relaunch, and reopening reducing activity back to zero with one pending task. The temporary task was then soft-deleted through the app; Insights returned to its empty state. Existing tasks, notes, categories, settings and permissions were preserved.

Successful runtime checks used the existing 720×1600 emulator with four virtual CPUs, SwiftShader, Vulkan disabled and temporary software-rendering/Impeller-off launch flags. The APK rendering configuration is unchanged. Android System UI timeouts and a UIAutomator connection timeout required Wait/retry; the fatal log entry belongs to the UIAutomator shell process, not DAYFLOW. No unhandled Flutter/database exception appeared in the checked logs. These are debug emulator checks and establish neither release performance nor physical-device coverage. Final singular/plural copy edits are checked by the focused widget suite and final build; the verified data/query code is unchanged.

Device captures are in ignored `build/m8-insights-*-device.png`, including Day/Week/Month, the data sheet, restart, reopening and the final clean empty view. The emulator was stopped afterward. Broader Android/OEM coverage, performance and release validation remain M10. M9 is the floating companion proof of concept; its native database write/concurrency gate remains mandatory before full overlay UI.
