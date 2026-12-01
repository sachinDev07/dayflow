import 'package:drift/drift.dart';

import '../../core/utils/local_date.dart';
import '../../features/insights/domain/insights_range.dart';
import '../app_database.dart';

/// One read-only statement gives schedule and completion aggregates one snapshot.
/// Local midnight boundaries are computed by Dart, including 23/25-hour days.
final class InsightsDao {
  InsightsDao(this._db, {DateTime Function(LocalDate)? dayStart})
    : _dayStart = dayStart ?? ((d) => DateTime(d.year, d.month, d.day));
  final AppDatabase _db;
  final DateTime Function(LocalDate) _dayStart;

  Stream<List<QueryRow>> watch(InsightsRequest request) {
    final range = request.queryRange;
    final variables = <Variable>[
      Variable.withString(range.first.toString()),
      Variable.withString(range.last.toString()),
    ];
    final cases = StringBuffer('CASE');
    for (final day in range.days) {
      // Construct the next civil midnight; never add 24h to a local midnight.
      final next = DateTime.utc(day.year, day.month, day.day + 1);
      final start = _dayStart(day).toUtc().millisecondsSinceEpoch;
      final end = next.year > 9999
          ? DateTime(10000).toUtc().millisecondsSinceEpoch
          : _dayStart(LocalDate.fromDateTime(next))
                .toUtc()
                .millisecondsSinceEpoch;
      cases.write(' WHEN t.completed_at >= ? AND t.completed_at < ? THEN ?');
      variables.addAll([
        Variable.withInt(start),
        Variable.withInt(end),
        Variable.withString(day.toString()),
      ]);
    }
    cases.write(' END');
    final firstEpoch = _dayStart(range.first).toUtc().millisecondsSinceEpoch;
    final last = range.last;
    final afterLast = DateTime.utc(last.year, last.month, last.day + 1);
    final endEpoch = afterLast.year > 9999
        ? DateTime(10000).toUtc().millisecondsSinceEpoch
        : _dayStart(LocalDate.fromDateTime(afterLast))
              .toUtc()
              .millisecondsSinceEpoch;
    // The shared UI clock is cached for a minute. Bound by the observed civil
    // day, so writes later in that minute appear immediately in this state view.
    final afterToday = DateTime.utc(
      request.today.year,
      request.today.month,
      request.today.day + 1,
    );
    final observedEnd = afterToday.year > 9999
        ? DateTime(10000).toUtc().millisecondsSinceEpoch
        : _dayStart(LocalDate.fromDateTime(afterToday))
              .toUtc()
              .millisecondsSinceEpoch;
    variables.addAll([
      Variable.withInt(firstEpoch),
      Variable.withInt(endEpoch),
      Variable.withInt(observedEnd),
    ]);
    return _db
        .customSelect(
          '''
      SELECT 0 AS kind, scheduled_date AS day, COUNT(*) AS planned,
        SUM(is_completed) AS done, 0 AS finished, NULL AS category_id,
        NULL AS name, NULL AS color, 0 AS archived
      FROM tasks
      WHERE deleted_at IS NULL AND scheduled_date >= ? AND scheduled_date <= ?
      GROUP BY scheduled_date
      UNION ALL
      SELECT 1 AS kind, $cases AS day, 0 AS planned, 0 AS done,
        COUNT(*) AS finished, t.category_id AS category_id,
        c.name AS name, c.color AS color, (c.deleted_at IS NOT NULL) AS archived
      FROM tasks t LEFT JOIN categories c ON c.id = t.category_id
      WHERE t.deleted_at IS NULL AND t.is_completed = 1
        AND t.completed_at >= ? AND t.completed_at < ? AND t.completed_at < ?
      GROUP BY day, t.category_id
    ''',
          variables: variables,
          readsFrom: {_db.tasks, _db.categories},
        )
        .watch();
  }
}
