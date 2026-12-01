import 'dart:async';

import 'package:dayflow/core/utils/local_date.dart';
import 'package:dayflow/database/app_database.dart';
import 'package:dayflow/database/daos/insights_dao.dart';
import 'package:dayflow/database/write_metadata.dart';
import 'package:dayflow/features/insights/data/sqlite_insights_repository.dart';
import 'package:dayflow/features/insights/domain/insights_range.dart';
import 'package:dayflow/features/insights/domain/insights_report.dart';
import 'package:dayflow/features/settings/data/sqlite_category_repository.dart';
import 'package:dayflow/features/settings/domain/category_entity.dart';
import 'package:dayflow/features/tasks/data/sqlite_task_repository.dart';
import 'package:dayflow/features/tasks/domain/task_entity.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

void main() {
  late AppDatabase db;
  late SqliteInsightsRepository insights;
  final now = DateTime.utc(2026, 12, 1, 12);
  final today = LocalDate(2026, 12, 1);
  final request = InsightsRequest(InsightsPeriod.day, today, now);
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    insights = SqliteInsightsRepository(
      InsightsDao(db, dayStart: (d) => DateTime.utc(d.year, d.month, d.day)),
    );
  });
  tearDown(() => db.close());

  Future<String> insert(
    LocalDate scheduled, {
    DateTime? finished,
    String? category,
    bool deleted = false,
  }) async {
    final id = const Uuid().v4();
    final epoch = finished?.millisecondsSinceEpoch;
    await db
        .into(db.tasks)
        .insert(
          TasksCompanion.insert(
            id: id,
            title: 'Test task',
            scheduledDate: '$scheduled',
            categoryId: Value(category),
            isCompleted: Value(finished != null),
            completedAt: Value(epoch),
            createdAt: 0,
            updatedAt: epoch ?? 0,
            deletedAt: Value(deleted ? epoch ?? 0 : null),
          ),
        );
    return id;
  }

  test('Scheduled progress and actual completion activity use their own dates and exclude deletion', () async {
    await insert(today);
    await insert(today, finished: DateTime.utc(2026, 11, 30, 10));
    await insert(LocalDate(2026, 11, 29), finished: now);
    await insert(LocalDate(2026, 12, 3), finished: now);
    await insert(today, finished: now, deleted: true);
    await insert(LocalDate(2026, 12, 4), finished: DateTime.utc(2026, 12, 2));
    final report = await insights.watch(request).first;
    expect(report.planned, 2);
    expect(report.done, 1);
    expect(report.pending, 1);
    expect(report.finished, 2);
    expect(report.rate, .5);
    expect(report.categories.single.name, 'Uncategorized');
    expect(report.categories.single.count, 2);
    expect(
      report.days
          .singleWhere((d) => d.date == LocalDate(2026, 11, 30))
          .finished,
      1,
    );
    expect(
      report.days.singleWhere((d) => d.date == LocalDate(2026, 12, 2)).finished,
      0,
    );
  });

  test('Actual task/category mutations react, retain archived references, and remove reopened completions', () async {
    final metadata = WriteMetadata(
      now: () => DateTime.utc(2026, 12, 1, 10).millisecondsSinceEpoch,
    );
    final tasks = SqliteTaskRepository(db, metadata);
    final categories = SqliteCategoryRepository(db, metadata);
    final category = await categories.create(
      const CategoryInput(name: 'Work', color: 0x7C5CFF),
    );
    final events = StreamController<InsightsReport>.broadcast();
    final sub = insights
        .watch(request)
        .listen(events.add, onError: events.addError);
    addTearDown(() async {
      await sub.cancel();
      await events.close();
    });
    Future<InsightsReport> mutate(
      Future<void> Function() action,
      bool Function(InsightsReport) match,
    ) async {
      final next = events.stream
          .firstWhere(match)
          .timeout(const Duration(seconds: 5));
      await action();
      return next;
    }

    await events.stream.first;
    late String id;
    await mutate(() async {
      id = (await tasks.create(
        TaskInput(
          title: 'Live task',
          scheduledDate: today,
          categoryId: category.id,
        ),
      )).id;
    }, (r) => r.planned == 1);
    await mutate(
      () => tasks.setCompleted(id, true).then((_) {}),
      (r) => r.finished == 1,
    );
    await mutate(
      () => categories
          .update(
            category.id,
            const CategoryInput(name: 'Focus', color: 0x438BE3),
          )
          .then((_) {}),
      (r) => r.categories.single.name == 'Focus',
    );
    final archived = await mutate(
      () => categories.softDelete(category.id),
      (r) => r.categories.single.archived,
    );
    expect(archived.categories.single.id, category.id);
    expect(archived.categories.single.color, 0x438BE3);
    await mutate(
      () => tasks
          .update(
            id,
            TaskInput(
              title: 'Moved',
              scheduledDate: LocalDate(2026, 11, 29),
              categoryId: category.id,
            ),
          )
          .then((_) {}),
      (r) => r.planned == 0 && r.finished == 1,
    );
    await mutate(() => tasks.softDelete(id), (r) => r.finished == 0);
    await mutate(() => tasks.restore(id), (r) => r.finished == 1);
    final reopened = await mutate(
      () => tasks.setCompleted(id, false).then((_) {}),
      (r) => r.finished == 0,
    );
    expect(reopened.categories, isEmpty);
  });

  test('New completions within a cached clock minute appear immediately; future days stay excluded', () async {
    await insert(today, finished: now.add(const Duration(seconds: 30)));
    await insert(LocalDate(2026, 12, 2), finished: DateTime.utc(2026, 12, 2));
    final report = await insights.watch(request).first;
    expect(report.finished, 1);
    expect(report.categories.single.count, 1);
  });

  test('A rolled-back mutation does not change statistics or schema', () async {
    await db.initialize();
    await expectLater(
      db.transaction(() async {
        await insert(today, finished: now);
        throw StateError('Rollback');
      }),
      throwsStateError,
    );
    expect((await insights.watch(request).first).empty, isTrue);
    expect(
      (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
        'user_version',
      ),
      1,
    );
  });

  test(
    'Local midnight uses half-open UTC boundaries, including a positive offset',
    () async {
      final local = SqliteInsightsRepository(
        InsightsDao(
          db,
          dayStart: (d) => DateTime.utc(
            d.year,
            d.month,
            d.day,
          ).subtract(const Duration(hours: 5, minutes: 30)),
        ),
      );
      await insert(
        today,
        finished: DateTime.utc(2026, 11, 30, 18, 29, 59, 999),
      );
      await insert(today, finished: DateTime.utc(2026, 11, 30, 18, 30));
      final result = await local.watch(request).first;
      expect(result.finished, 1);
      expect(
        result.days
            .singleWhere((d) => d.date == LocalDate(2026, 11, 30))
            .finished,
        1,
      );
    },
  );

  test(
    'A 23-hour spring day and repeated fall hour count each completion once',
    () async {
      final spring = SqliteInsightsRepository(
        InsightsDao(
          db,
          dayStart: (d) => DateTime.utc(d.year, d.month, d.day).add(
            Duration(hours: d.compareTo(LocalDate(2026, 3, 9)) < 0 ? 5 : 4),
          ),
        ),
      );
      await insert(
        LocalDate(2026, 3, 8),
        finished: DateTime.utc(2026, 3, 9, 3, 59),
      );
      await insert(
        LocalDate(2026, 3, 8),
        finished: DateTime.utc(2026, 3, 9, 4),
      );
      final springReport = await spring
          .watch(
            InsightsRequest(
              InsightsPeriod.day,
              LocalDate(2026, 3, 8),
              DateTime.utc(2026, 3, 9, 12),
            ),
          )
          .first;
      expect(springReport.finished, 1);
      final fall = SqliteInsightsRepository(
        InsightsDao(
          db,
          dayStart: (d) => DateTime.utc(d.year, d.month, d.day).add(
            Duration(hours: d.compareTo(LocalDate(2026, 11, 2)) < 0 ? 4 : 5),
          ),
        ),
      );
      await insert(
        LocalDate(2026, 11, 1),
        finished: DateTime.utc(2026, 11, 1, 5, 30),
      );
      await insert(
        LocalDate(2026, 11, 1),
        finished: DateTime.utc(2026, 11, 1, 6, 30),
      );
      expect(
        (await fall
                .watch(
                  InsightsRequest(
                    InsightsPeriod.day,
                    LocalDate(2026, 11, 1),
                    DateTime.utc(2026, 11, 2, 12),
                  ),
                )
                .first)
            .finished,
        2,
      );
    },
  );

  test('Thousands of completions aggregate to bounded day/category rows without task content', () async {
    await db.batch(
      (batch) => batch.insertAll(
        db.tasks,
        List.generate(
          3000,
          (_) => TasksCompanion.insert(
            id: const Uuid().v4(),
            title: 'Private text',
            scheduledDate: '$today',
            createdAt: 0,
            updatedAt: now.millisecondsSinceEpoch,
            isCompleted: const Value(true),
            completedAt: Value(now.millisecondsSinceEpoch),
          ),
        ),
      ),
    );
    final rows = await InsightsDao(
      db,
      dayStart: (d) => DateTime.utc(d.year, d.month, d.day),
    ).watch(request).first;
    expect(rows.length, 2);
    expect(rows.any((r) => r.data.containsKey('title')), isFalse);
    expect((await insights.watch(request).first).finished, 3000);
  });
}
