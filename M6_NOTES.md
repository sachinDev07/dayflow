# M6: Notes

Completed 30 November 2026 (Asia/Calcutta), building on M5 and the accepted Home/theme revision. The product brief and supplied design assets remain unchanged.

## Scope and design

The Notes tab follows `design-preferences/04_dayflow_notes_screen_design.png`: compact heading and search, category chips, quiet note rows, pinned notes above recent groups, a purple gradient create action, a writing sheet, and a separate reading view. It uses the accepted typography, colors, shared components and five-tab navigation. No sample notes or categories are seeded.

The list searches titles and content together, ignoring case and treating punctuation literally. Category selection combines with search. Groups use each note's local modification date: Today, Yesterday, This week (the preceding six days), and Older. Pins form their own first group. Undated notes remain independent; a note's associated date is distinct from its modification date.

The editor supports optional title, plain multiline content, bullet insertion and `[ ]` checklists. The reading view makes checklists interactive, persists their checked state, and supports edit, pin/unpin, sharing and deletion. Rich text, attachments and document-style editing are not introduced. Share text preserves plain bullet/checklist notation.

## Data and architecture

- Existing `NoteEntity`, `NoteRepository`, `SqliteNoteRepository`, `NoteDao` and schema v1 remain the persistence foundation. Repository writes now reject notes with neither a nonblank title nor nonblank content. Title-only and content-only notes are valid. Content whitespace/line breaks are otherwise preserved.
- Riverpod supplies one reactive active-note stream, derived detail state, and optional linked-task reads. Presentation does not execute SQL. Existing repository ordering supplies pins first, then descending modification time, with ID tie breaking.
- Search/filtering is a pure in-memory projection of the existing note stream. Rendering is lazy, and tests exercise 110 additional notes. This avoids adding FTS or a duplicate database for M6; very large notebooks may justify a paginated/search query later.
- Date, category and task associations are optional and independent. The task picker browses real tasks by date and allows completed tasks. Linking a task does not assign a note date. Existing archived-category/deleted-task references survive edits until explicitly changed or removed, consistent with repository rules.
- Saving keeps note IDs, creation times and pin state. Calendar's existing aggregate watches the same notes table, so dated-note creation, removal of the date, and deletion/restoration update its markers without counters or manual synchronization.
- Detail routes use GoRouter outside the main shell so the reading view matches the supplied board. Back returns to the list with its search/filter state intact. Top-level tab replacement remains unchanged.

No table, schema version, generated database code, migration snapshot or package changes are required.

## Saving, failures and lifecycle

M6 uses explicit Save, with a fixed reachable action above the keyboard. It never creates an empty record automatically. Close and Android Back require confirmation before discarding changed input; modal barrier taps and drag dismissal are disabled. A pending write blocks duplicate saves and dismissal. Failed saves retain all writing and associations with an inline retry message. Explicitly saved records persist across process restarts; unsaved writing is not guaranteed to survive OS process termination. Persistent draft recovery is outside this milestone.

Notes list/detail reads, category reads and task-picker reads have recovery actions. Pin, checklist, delete, restore and share failures are surfaced. Deletion requires confirmation and provides eight seconds of Undo on the list. Restore retains the original identity and associations. Missing/deleted detail records show a clear unavailable state.

## Android sharing

An injectable `NoteSharing` service isolates the platform channel from widgets. `MainActivity` registers the small `com.dayflow.dayflow/share` text channel. It invokes Android's `ACTION_SEND` chooser for the explicitly selected note; IDs, category IDs and task IDs are not included. There are no new permissions or dependencies. Opening the chooser does not imply that content was delivered. Flutter/platform failures are shown in the reading view.

This follows [Flutter platform channels](https://docs.flutter.dev/platform-integration/platform-channels) and [Android text sharing](https://developer.android.com/develop/ui/compose/sharing/send). The bridge is limited to note sharing; overlay services and native database access remain M9.

## Verification

Verification on 30 November 2026: all **76 tests passed** (60 existing checks plus 16 M6 checks), static analysis found no issues, and all 93 Dart files passed formatting. Notes checks exercise independent/title-only/content-only creation, literal combined search, categories/pins, optional date/task links, Calendar markers, checklist updates, edit/delete/Undo identity, unsaved-change protection, pending-write guarding, failed reads/writes/sharing, archived associations, file-backed reopen persistence, lazy rendering, and small-screen/dark/200% text layouts.

The Android debug build succeeded, including compilation of the Kotlin share handler. APK metadata remains DAYFLOW, `com.dayflow.dayflow`, minimum API 24 and target API 36. The installable copy is `build/dayflow-m6-notes-debug.apk`.

Installed-app checks passed on the Android 16/API 36 emulator at 720×1600 and density 280: opening Notes, keyboard-aware creation, checklist insertion, attaching November 30, saving, persistence after emulator restart, the reading view, pinning, the Calendar note marker/count, and the Android Sharesheet with the selected title/content. The chooser was cancelled without selecting a recipient. Checklist toggling, delete confirmation and Undo also passed. The single temporary note was then soft-deleted; app data was not cleared.

The normal-rendering attempts encountered System UI timeouts and two Windows access violations (`0xc0000005`) in `qemu-system-x86_64-headless.exe`. Disabling emulator Vulkan alone did not resolve this. The successful final check used temporary launch extras `enable-software-rendering=true` and `enable-impeller=false`, verified against the installed Flutter SDK. These extras do not modify the APK or production rendering configuration. GPU/emulator stability and physical-device coverage remain limitations; this is not a release-performance assessment.

Native review captures include `build/m6-note-editor-filled.png`, `build/m6-note-detail-device.png`, `build/m6-android-share-sheet.png`, `build/m6-calendar-note-marker.png`, `build/m6-checklist-checked.png`, and `build/m6-notes-final.png`.

The checked successful-run app log contains no Flutter exceptions, layout overflows or fatal Android runtime errors. The SDK logged its expected notice about the temporary Impeller opt-out. The emulator was stopped after cleanup. No commit or push was made, and the existing uncommitted Home/M5 work was preserved.

```powershell
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
flutter test --concurrency=1
flutter build apk --debug
```

Review renders use isolated, test-only SQLite records and the actual Flutter widgets:

```powershell
flutter test test/notes --concurrency=1 --dart-define=DAYFLOW_EXPORT_PREVIEWS=true
```

Ignored outputs are in `build/ui-review/`: `notes-light.png`, `note-detail-light.png`, `note-editor-light.png`, `notes-dark-large-text.png`, and `note-detail-dark-large-text.png`. These actual Flutter renders were visually reviewed. Test fixtures do not populate the application database.

M7 follows: reminders, notification permission handling, appearance settings, categories and Settings UI.
