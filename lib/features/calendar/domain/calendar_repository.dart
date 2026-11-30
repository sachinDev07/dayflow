import '../../../core/utils/local_date.dart';
import 'calendar_month.dart';

final class CalendarDaySummary {
  const CalendarDaySummary({
    required this.date,
    required this.taskCount,
    required this.noteCount,
  });
  final LocalDate date;
  final int taskCount;
  final int noteCount;
}

abstract interface class CalendarRepository {
  /// Includes adjacent dates visible in the grid; excludes deleted/undated rows.
  Stream<List<CalendarDaySummary>> watchMonth(CalendarMonth month);
}
