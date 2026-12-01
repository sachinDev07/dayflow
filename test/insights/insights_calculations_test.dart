import 'package:dayflow/core/utils/local_date.dart';
import 'package:dayflow/features/insights/domain/insights_range.dart';
import 'package:dayflow/features/insights/domain/insights_report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Ranges are Monday-first, handle leap years, and stop at supported limits',
    () {
      final week = InsightsRange.forDate(
        InsightsPeriod.week,
        LocalDate(2026, 12, 1),
      );
      expect(week.first, LocalDate(2026, 11, 30));
      expect(week.last, LocalDate(2026, 12, 6));
      expect(
        InsightsRange.forDate(
          InsightsPeriod.month,
          LocalDate(2028, 2, 3),
        ).days.length,
        29,
      );
      final earliest = InsightsRequest(
        InsightsPeriod.week,
        LocalDate(1, 1, 1),
        DateTime(1, 1, 1),
      );
      expect(earliest.previous, isNull);
      expect(earliest.shift(1), isNull);
      final latest = InsightsRequest(
        InsightsPeriod.week,
        LocalDate(9999, 12, 31),
        DateTime(9999, 12, 31),
      );
      expect(latest.range.last, LocalDate(9999, 12, 31));
      expect(latest.shift(1), isNull);
      expect(latest.queryRange.days.length, lessThanOrEqualTo(14));
    },
  );

  test(
    'Comparison matches complete days and clamps mismatched month lengths',
    () {
      final current = InsightsRequest(
        InsightsPeriod.month,
        LocalDate(2026, 3, 31),
        DateTime(2026, 3, 31, 12),
      );
      expect(current.comparison!.current.last, LocalDate(2026, 3, 28));
      expect(current.comparison!.previous.last, LocalDate(2026, 2, 28));
      expect(current.queryRange.days.length, 59);
      final firstDay = InsightsRequest(
        InsightsPeriod.month,
        LocalDate(2026, 12, 1),
        DateTime(2026, 12, 1),
      );
      expect(firstDay.comparison, isNull);
      final midweek = InsightsRequest(
        InsightsPeriod.week,
        LocalDate(2026, 12, 2),
        DateTime(2026, 12, 2, 12),
      );
      expect(midweek.comparison!.current.last, LocalDate(2026, 12, 1));
      expect(midweek.comparison!.previous.last, LocalDate(2026, 11, 24));
    },
  );

  test('Average daily rate differs from overall progress and excludes unscheduled/future days', () {
    final request = InsightsRequest(
      InsightsPeriod.week,
      LocalDate(2026, 12, 1),
      DateTime(2026, 12, 1, 12),
    );
    final report = InsightsReport(
      request: request,
      categories: [],
      days: [
        InsightsDay(LocalDate(2026, 11, 30), planned: 2, done: 2, finished: 3),
        InsightsDay(LocalDate(2026, 12, 1), planned: 1, finished: 3),
        InsightsDay(LocalDate(2026, 12, 2), planned: 10, done: 10),
      ],
    );
    expect(report.rate, closeTo(2 / 3, .00001));
    expect(report.averageRate, .5);
    expect(report.finished, 6);
    expect(report.pending, 1);
    expect(report.activeDays, 2);
    expect(report.busiestDays.length, 2);
    expect(report.comparison, isNull);
  });

  test(
    'No denominator stays undefined; one active day cannot establish a pattern',
    () {
      final request = InsightsRequest(
        InsightsPeriod.day,
        LocalDate(2026, 12, 1),
        DateTime(2026, 12, 1, 12),
      );
      final empty = InsightsReport(request: request, days: [], categories: []);
      expect(empty.empty, isTrue);
      expect(empty.rate, isNull);
      expect(empty.averageRate, isNull);
      final early = InsightsReport(
        request: request,
        categories: [],
        days: [InsightsDay(request.anchor, finished: 1)],
      );
      expect(early.empty, isFalse);
      expect(early.earlyHistory, isTrue);
      expect(early.busiestDays, isEmpty);
    },
  );
}
