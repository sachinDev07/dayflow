import '../../../core/utils/local_date.dart';
import '../../../database/daos/calendar_dao.dart';
import '../domain/calendar_month.dart';
import '../domain/calendar_repository.dart';

final class SqliteCalendarRepository implements CalendarRepository {
  SqliteCalendarRepository(this._dao);
  final CalendarDao _dao;

  @override
  Stream<List<CalendarDaySummary>> watchMonth(CalendarMonth month) => _dao
      .watchRange(
        month.firstVisibleDay.toString(),
        month.lastVisibleDay.toString(),
      )
      .map(
        (rows) => rows
            .map(
              (row) => CalendarDaySummary(
                date: LocalDate.parse(row.read<String>('day')),
                taskCount: row.read<int>('task_count'),
                noteCount: row.read<int>('note_count'),
              ),
            )
            .toList(growable: false),
      );
}
