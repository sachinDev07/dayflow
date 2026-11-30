import 'package:drift/drift.dart';

import '../app_database.dart';

/// Read-only aggregate; no generated accessor or schema change is needed.
final class CalendarDao {
  CalendarDao(this._db);
  final AppDatabase _db;

  Stream<List<QueryRow>> watchRange(String firstDate, String lastDate) => _db
      .customSelect(
        '''
    SELECT day, SUM(task_count) AS task_count, SUM(note_count) AS note_count
    FROM (
      SELECT scheduled_date AS day, COUNT(*) AS task_count, 0 AS note_count
      FROM tasks
      WHERE deleted_at IS NULL AND scheduled_date >= ? AND scheduled_date <= ?
      GROUP BY scheduled_date
      UNION ALL
      SELECT note_date AS day, 0 AS task_count, COUNT(*) AS note_count
      FROM notes
      WHERE deleted_at IS NULL AND note_date >= ? AND note_date <= ?
      GROUP BY note_date
    )
    GROUP BY day
    ORDER BY day
    ''',
        variables: [
          Variable.withString(firstDate),
          Variable.withString(lastDate),
          Variable.withString(firstDate),
          Variable.withString(lastDate),
        ],
        readsFrom: {_db.tasks, _db.notes},
      )
      .watch();
}
