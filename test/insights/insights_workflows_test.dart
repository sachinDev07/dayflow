import 'dart:async';

import 'package:dayflow/app/app.dart';
import 'package:dayflow/app/router/app_router.dart';
import 'package:dayflow/core/utils/local_date.dart';
import 'package:dayflow/database/app_database.dart';
import 'package:dayflow/database/daos/insights_dao.dart';
import 'package:dayflow/database/database_providers.dart';
import 'package:dayflow/database/write_metadata.dart';
import 'package:dayflow/features/insights/application/insights_providers.dart';
import 'package:dayflow/features/insights/data/sqlite_insights_repository.dart';
import 'package:dayflow/features/insights/domain/insights_range.dart';
import 'package:dayflow/features/insights/domain/insights_report.dart';
import 'package:dayflow/features/insights/domain/insights_repository.dart';
import 'package:dayflow/features/insights/presentation/insights_charts.dart';
import 'package:dayflow/features/insights/presentation/insights_summary.dart';
import 'package:dayflow/features/reminders/application/reminder_coordinator.dart';
import 'package:dayflow/features/reminders/application/reminder_platform.dart';
import 'package:dayflow/features/settings/domain/app_preferences.dart';
import 'package:dayflow/features/settings/domain/category_entity.dart';
import 'package:dayflow/features/tasks/application/task_providers.dart';
import 'package:dayflow/features/tasks/domain/task_entity.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../support/fake_reminders.dart';
import '../support/ui_review.dart';

class ControlledInsights implements InsightsRepository {
  ControlledInsights(this.delegate);
  final InsightsRepository delegate;
  bool fail = false;
  Completer<void>? gate;
  final requests = <InsightsRequest>[];
  @override
  Stream<InsightsReport> watch(InsightsRequest request) {
    requests.add(request);
    if (gate != null) {
      return gate!.future.asStream().asyncExpand(
        (_) => delegate.watch(request),
      );
    }
    return fail
        ? Stream.error(StateError('Injected read failure'))
        : delegate.watch(request);
  }
}

void main() {
  initializeUiReview();
  setUpAll(loadUiReviewFonts);
  late AppDatabase db;
  late ProviderContainer container;
  late ControlledInsights source;
  var now = DateTime(2026, 12, 15, 12);
  final boundary = GlobalKey();
  setUp(() {
    now = DateTime(2026, 12, 15, 12);
    db = AppDatabase(NativeDatabase.memory());
    source = ControlledInsights(SqliteInsightsRepository(InsightsDao(db)));
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        writeMetadataProvider.overrideWithValue(
          WriteMetadata(now: () => now.millisecondsSinceEpoch),
        ),
        localClockProvider.overrideWithValue(() => now),
        currentTimeProvider.overrideWith((ref) => now),
        reminderRuntimeProvider.overrideWith((ref) {}),
        reminderPlatformProvider.overrideWithValue(FakeReminders()),
        insightsRepositoryProvider.overrideWithValue(source),
      ],
    );
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> launch(
    WidgetTester tester, {
    Size size = const Size(390, 900),
    double scale = 1,
    bool settle = true,
  }) async {
    configureReviewViewport(tester, size: size, scale: scale);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: UncontrolledProviderScope(
          container: container,
          child: const DayflowApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    container.read(appRouterProvider).go('/insights');
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<void> top(WidgetTester tester) async {
    final scrollable = find
        .descendant(
          of: find.byKey(const PageStorageKey('insights-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        160,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  InsightsReport summary(WidgetTester tester) =>
      tester.widget<InsightsSummary>(find.byType(InsightsSummary)).report;
  Future<void> seed({bool longCategories = false}) async {
    final categories = container.read(categoryRepositoryProvider);
    final ids = <String>[];
    for (var i = 0; i < (longCategories ? 9 : 3); i++) {
      ids.add(
        (await categories.create(
          CategoryInput(
            name: longCategories
                ? 'A long category name for accessible reading number $i'
                : ['Work', 'Personal', 'Learning'][i],
            color: [0x7C5CFF, 0x438BE3, 0x58B76B][i % 3],
          ),
        )).id,
      );
    }
    final records = <TasksCompanion>[];
    for (var offset = 0; offset < 15; offset++) {
      final day = LocalDate.fromDateTime(now).addDays(-offset);
      final finished = DateTime(
        day.year,
        day.month,
        day.day,
        9,
      ).millisecondsSinceEpoch;
      for (var n = 0; n < 1 + offset % 4; n++) {
        records.add(
          TasksCompanion.insert(
            id: const Uuid().v4(),
            title: 'Review fixture',
            scheduledDate: '$day',
            categoryId: drift.Value(ids[(offset + n) % ids.length]),
            createdAt: 0,
            updatedAt: finished,
            isCompleted: const drift.Value(true),
            completedAt: drift.Value(finished),
          ),
        );
      }
    }
    records.add(
      TasksCompanion.insert(
        id: const Uuid().v4(),
        title: 'Next step',
        scheduledDate: '${LocalDate.fromDateTime(now)}',
        createdAt: 0,
        updatedAt: 0,
      ),
    );
    await db.batch((batch) => batch.insertAll(db.tasks, records));
  }

  testWidgets(
    'Empty state shows no invented charts; definitions explain the counts',
    (tester) async {
      await launch(tester);
      expect(find.text('Room for a fresh start'), findsOneWidget);
      expect(find.byType(InsightsChart), findsNothing);
      await tap(tester, find.byTooltip('How Insights are counted'));
      expect(
        find.textContaining('Moving, reopening or deleting'),
        findsOneWidget,
      );
      await tap(tester, find.text('Got it'));
      await tap(tester, find.text('Open Home'));
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        '/home',
      );
    },
  );

  testWidgets(
    'Task completion from Home and reopening while viewing Insights update the same stored data',
    (tester) async {
      final tasks = container.read(taskRepositoryProvider);
      final task = await tasks.create(
        TaskInput(
          title: 'Finish one step',
          scheduledDate: LocalDate.fromDateTime(now),
        ),
      );
      await launch(tester);
      expect(summary(tester).finished, 0);
      expect(summary(tester).pending, 1);
      await tap(tester, find.byKey(const ValueKey('/home')));
      await tap(tester, find.byTooltip('Complete task'));
      await tap(tester, find.byKey(const ValueKey('/insights')));
      expect(summary(tester).finished, 1);
      expect(summary(tester).rate, 1);
      await tasks.setCompleted(task.id, false);
      await tester.pumpAndSettle();
      expect(summary(tester).finished, 0);
      expect(summary(tester).pending, 1);
    },
  );

  testWidgets(
    'Read failures retry; Day/Week/Month navigation and chart data stay truthful',
    (tester) async {
      await seed();
      source.fail = true;
      await launch(tester);
      expect(find.text('Retry Insights'), findsOneWidget);
      expect(find.byType(InsightsSummary), findsNothing);
      source.fail = false;
      await tap(tester, find.text('Retry Insights'));
      expect(summary(tester).finished, 1);
      await tap(tester, find.byKey(const ValueKey('insights-week')));
      expect(summary(tester).request.range.first, LocalDate(2026, 12, 14));
      expect(summary(tester).finished, 3);
      await tap(tester, find.text('View chart data'));
      expect(find.text('Insights data'), findsOneWidget);
      expect(find.text('Upcoming day'), findsWidgets);
      await tap(tester, find.byTooltip('Close Insights data'));
      await top(tester);
      await tap(tester, find.byKey(const ValueKey('insights-month')));
      expect(find.text('Focus areas'), findsOneWidget);
      await tap(tester, find.byTooltip('Previous month'));
      expect(source.requests.last.range.first, LocalDate(2026, 11, 1));
      expect(find.text('Room for a fresh start'), findsOneWidget);
      await tap(tester, find.byTooltip('Next month'));
      expect(source.requests.last.range.first, LocalDate(2026, 12, 1));
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (w) => w is IconButton && w.tooltip == 'Next month',
              ),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'Following Today refreshes after midnight; an explicit historical date stays selected',
    (tester) async {
      await launch(tester);
      await tap(tester, find.text('Dec 15, 2026'));
      await tap(tester, find.text('14'));
      await tap(tester, find.text('OK'));
      expect(source.requests.last.anchor, LocalDate(2026, 12, 14));
      await tap(tester, find.text('Today'));
      now = DateTime(2026, 12, 16, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(source.requests.last.anchor, LocalDate(2026, 12, 16));
      await tap(tester, find.byTooltip('Previous day'));
      expect(source.requests.last.anchor, LocalDate(2026, 12, 15));
      now = DateTime(2026, 12, 17, 1);
      container.invalidate(currentTimeProvider);
      await tester.pumpAndSettle();
      expect(source.requests.last.anchor, LocalDate(2026, 12, 15));
      await tap(tester, find.text('Today'));
      expect(source.requests.last.anchor, LocalDate(2026, 12, 17));
    },
  );

  testWidgets(
    'Light and dark Insights match the reference hierarchy with real SQLite fixtures',
    (tester) async {
      await seed();
      await launch(tester);
      await exportUiReview(tester, boundary, 'insights-day-light');
      await tap(tester, find.byKey(const ValueKey('insights-week')));
      await top(tester);
      await exportUiReview(tester, boundary, 'insights-week-light');
      await tap(tester, find.byKey(const ValueKey('insights-month')));
      await top(tester);
      await exportUiReview(tester, boundary, 'insights-month-light');
      await container
          .read(settingsRepositoryProvider)
          .write(const AppPreferences(themeMode: AppThemePreference.dark));
      await tester.pumpAndSettle();
      await exportUiReview(tester, boundary, 'insights-month-dark');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'A pending read shows loading and resolves to a real empty state',
    (tester) async {
      source.gate = Completer<void>();
      await launch(tester, settle: false);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(InsightsChart), findsNothing);
      source.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Room for a fresh start'), findsOneWidget);
    },
  );

  testWidgets(
    '320px and 200% text retain navigation, long category labels, and readable chart data in both themes',
    (tester) async {
      await seed(longCategories: true);
      await launch(tester, size: const Size(320, 568), scale: 2);
      for (final theme in [AppThemePreference.light, AppThemePreference.dark]) {
        await container
            .read(settingsRepositoryProvider)
            .write(AppPreferences(themeMode: theme));
        await tester.pumpAndSettle();
        for (final period in InsightsPeriod.values) {
          await top(tester);
          await tap(tester, find.byKey(ValueKey('insights-${period.name}')));
          await tap(tester, find.text('View chart data'));
          expect(find.text('Insights data'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tap(tester, find.byTooltip('Close Insights data'));
        }
      }
      expect(tester.takeException(), isNull);
    },
  );
}
