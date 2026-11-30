import 'package:dayflow/core/utils/local_date.dart';
import 'package:dayflow/features/calendar/domain/calendar_month.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Month lengths use Gregorian leap rules and clamp selection correctly',
    () {
      expect(CalendarMonth(2024, 2).daysInMonth, 29);
      expect(CalendarMonth(2025, 2).dateForDay(31), LocalDate(2025, 2, 28));
      expect(CalendarMonth(1900, 2).daysInMonth, 28);
      expect(CalendarMonth(2000, 2).daysInMonth, 29);
      expect(CalendarMonth(2026, 1).shift(1), CalendarMonth(2026, 2));
      expect(CalendarMonth(2026, 12).shift(1), CalendarMonth(2027, 1));
      expect(CalendarMonth(2026, 1).shift(-1), CalendarMonth(2025, 12));
    },
  );

  test('Monday-first grids have complete weeks including adjacent dates', () {
    final january = CalendarMonth(2025, 1);
    expect(january.cells.length, 35);
    expect(january.firstVisibleDay, LocalDate(2024, 12, 30));
    expect(january.lastVisibleDay, LocalDate(2025, 2, 2));
    expect(CalendarMonth(2021, 2).cells.length, 28);
    expect(CalendarMonth(2026, 11).cells.length, 42);
    final dates = CalendarMonth(2026, 11).cells.whereType<LocalDate>().toList();
    for (var i = 1; i < dates.length; i++) {
      expect(dates[i], dates[i - 1].addDays(1));
    }
  });

  test('Calendar bounds never construct out-of-range dates or months', () {
    expect(() => CalendarMonth(0, 1), throwsArgumentError);
    expect(() => CalendarMonth(2026, 13), throwsArgumentError);
    expect(CalendarMonth(1, 1).shift(-1), isNull);
    expect(CalendarMonth(9999, 12).shift(1), isNull);
    expect(CalendarMonth(2026, 11).shift(10000000), isNull);
    expect(CalendarMonth(9999, 12).cells.last, isNull);
    expect(CalendarMonth(9999, 12).lastVisibleDay, LocalDate(9999, 12, 31));
    expect(
      CalendarMonth.fromDate(LocalDate(2026, 11, 30)),
      CalendarMonth(2026, 11),
    );
  });
}
