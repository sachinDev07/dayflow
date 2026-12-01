import '../../../core/utils/local_date.dart';
import '../../calendar/domain/calendar_month.dart';

enum InsightsPeriod { day, week, month }

/// Inclusive calendar dates; day arithmetic never uses local 24-hour durations.
final class InsightsRange {
  const InsightsRange(this.first, this.last);
  factory InsightsRange.forDate(InsightsPeriod period, LocalDate date) {
    switch (period) {
      case InsightsPeriod.day:
        return InsightsRange(date, date);
      case InsightsPeriod.week:
        final first = date.addDays(
          1 - DateTime.utc(date.year, date.month, date.day).weekday,
        );
        final end = DateTime.utc(first.year, first.month, first.day + 6);
        return InsightsRange(
          first,
          end.year > 9999
              ? LocalDate(9999, 12, 31)
              : LocalDate.fromDateTime(end),
        );
      case InsightsPeriod.month:
        final month = CalendarMonth.fromDate(date);
        return InsightsRange(month.firstDay, month.lastDay);
    }
  }
  final LocalDate first;
  final LocalDate last;
  bool contains(LocalDate day) =>
      first.compareTo(day) <= 0 && last.compareTo(day) >= 0;
  List<LocalDate> get days {
    final length =
        DateTime.utc(
          last.year,
          last.month,
          last.day,
        ).difference(DateTime.utc(first.year, first.month, first.day)).inDays +
        1;
    return List.generate(
      length,
      (index) => first.addDays(index),
      growable: false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is InsightsRange && first == other.first && last == other.last;
  @override
  int get hashCode => Object.hash(first, last);
}

/// A bounded request captures the clock once, keeping all metrics consistent.
final class InsightsRequest {
  InsightsRequest(this.period, this.anchor, this.now)
    : range = InsightsRange.forDate(period, anchor),
      today = LocalDate.fromDateTime(now);
  final InsightsPeriod period;
  final LocalDate anchor;
  final DateTime now;
  final InsightsRange range;
  final LocalDate today;

  InsightsRange? get previous {
    if (range.first == LocalDate(1, 1, 1)) return null;
    return InsightsRange.forDate(period, range.first.addDays(-1));
  }

  LocalDate get observedLast =>
      range.last.compareTo(today) > 0 ? today : range.last;
  InsightsRange get chartRange => period == InsightsPeriod.day
      ? InsightsRange.forDate(InsightsPeriod.week, anchor)
      : range;
  InsightsRange get queryRange {
    final first = previous?.first ?? range.first;
    return InsightsRange(
      first.compareTo(chartRange.first) < 0 ? first : chartRange.first,
      chartRange.last,
    );
  }

  /// Match complete calendar days. March 1–28 is comparable to February 1–28;
  /// an unfinished current day and unmatched month-end days are excluded.
  ({InsightsRange current, InsightsRange previous})? get comparison {
    final prior = previous;
    if (prior == null) return null;
    final eligible = range.days.where((d) => d.compareTo(today) < 0).length;
    final count = eligible.clamp(0, prior.days.length);
    if (count == 0) return null;
    return (
      current: InsightsRange(range.first, range.first.addDays(count - 1)),
      previous: InsightsRange(prior.first, prior.first.addDays(count - 1)),
    );
  }

  LocalDate? shift(int direction) {
    if (direction < 0) return previous?.first;
    if (range.last.compareTo(today) >= 0) return null;
    return range.last.addDays(1);
  }

  @override
  bool operator ==(Object other) =>
      other is InsightsRequest &&
      period == other.period &&
      anchor == other.anchor &&
      now == other.now &&
      now.timeZoneOffset == other.now.timeZoneOffset;
  @override
  int get hashCode => Object.hash(period, anchor, now, now.timeZoneOffset);
}
