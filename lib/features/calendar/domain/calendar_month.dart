import '../../../core/utils/local_date.dart';

/// Monday-first Gregorian month, with valid adjacent dates in its visible grid.
final class CalendarMonth {
  factory CalendarMonth(int year, int month) {
    LocalDate(year, month, 1);
    return CalendarMonth._(year, month);
  }
  const CalendarMonth._(this.year, this.month);
  factory CalendarMonth.fromDate(LocalDate date) =>
      CalendarMonth(date.year, date.month);

  final int year;
  final int month;
  LocalDate get firstDay => LocalDate(year, month, 1);
  int get daysInMonth => DateTime.utc(year, month + 1, 0).day;
  LocalDate get lastDay => LocalDate(year, month, daysInMonth);
  bool contains(LocalDate date) => date.year == year && date.month == month;
  LocalDate dateForDay(int day) =>
      LocalDate(year, month, day.clamp(1, daysInMonth));

  CalendarMonth? shift(int months) {
    final index = (year - 1) * 12 + month - 1 + months;
    if (index < 0 || index >= 9999 * 12) return null;
    return CalendarMonth(index ~/ 12 + 1, index % 12 + 1);
  }

  List<LocalDate?> get cells {
    final first = DateTime.utc(year, month, 1);
    final leading = first.weekday - DateTime.monday;
    final length = ((leading + daysInMonth + 6) ~/ 7) * 7;
    return List.generate(length, (index) {
      final date = DateTime.utc(year, month, index - leading + 1);
      return date.year < 1 || date.year > 9999
          ? null
          : LocalDate.fromDateTime(date);
    }, growable: false);
  }

  LocalDate get firstVisibleDay => cells.whereType<LocalDate>().first;
  LocalDate get lastVisibleDay => cells.whereType<LocalDate>().last;

  @override
  bool operator ==(Object other) =>
      other is CalendarMonth && year == other.year && month == other.month;
  @override
  int get hashCode => Object.hash(year, month);
}
