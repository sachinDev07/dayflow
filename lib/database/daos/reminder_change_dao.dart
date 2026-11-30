import 'package:drift/drift.dart';

import '../app_database.dart';

class ReminderChangeDao {
  ReminderChangeDao(this.db);
  final AppDatabase db;

  Stream<void> watchChanges() async* {
    await db.initialize();
    yield null;
    yield* db
        .tableUpdates(TableUpdateQuery.onAllTables([db.tasks, db.appSettings]))
        .map((_) {});
  }
}
