import '../../../core/utils/local_date.dart';
import 'insights_range.dart';

final class InsightsDay {
  const InsightsDay(
    this.date, {
    this.planned = 0,
    this.done = 0,
    this.finished = 0,
  });
  final LocalDate date;
  final int planned;
  final int done;
  final int finished;
  int get pending => planned - done;
  double? get rate => planned == 0 ? null : done / planned;
}

final class InsightsCategory {
  const InsightsCategory({
    required this.id,
    required this.name,
    required this.color,
    required this.count,
    this.archived = false,
  });
  final String? id;
  final String name;
  final int color;
  final int count;
  final bool archived;
  String get label => archived ? '$name (archived)' : name;
}

final class InsightsReport {
  InsightsReport({
    required this.request,
    required List<InsightsDay> days,
    required List<InsightsCategory> categories,
  }) : days = List.unmodifiable(days),
       categories = List.unmodifiable(categories);
  final InsightsRequest request;
  final List<InsightsDay> days;
  final List<InsightsCategory> categories;
  List<InsightsDay> within(InsightsRange range) => days
      .where(
        (d) => range.contains(d.date) && d.date.compareTo(request.today) <= 0,
      )
      .toList(growable: false);
  List<InsightsDay> get selected => within(request.range);
  int get planned => selected.fold(0, (sum, d) => sum + d.planned);
  int get done => selected.fold(0, (sum, d) => sum + d.done);
  int get pending => planned - done;
  int get finished => selected.fold(0, (sum, d) => sum + d.finished);
  int get activeDays => selected.where((d) => d.finished > 0).length;
  double? get rate => planned == 0 ? null : done / planned;

  /// Arithmetic mean across days with scheduled tasks; unscheduled days are gaps.
  double? get averageRate {
    final rates = selected.map((d) => d.rate).whereType<double>().toList();
    return rates.isEmpty ? null : rates.reduce((a, b) => a + b) / rates.length;
  }

  bool get empty => planned == 0 && finished == 0;
  List<InsightsDay> get _activityScope => request.period == InsightsPeriod.day
      ? within(request.chartRange)
      : selected;
  bool get earlyHistory =>
      _activityScope.where((d) => d.finished > 0).length < 2;
  List<InsightsDay> get busiestDays {
    final active = _activityScope.where((d) => d.finished > 0).toList();
    if (active.length < 2) return const [];
    final maximum = active
        .map((d) => d.finished)
        .reduce((a, b) => a > b ? a : b);
    return active.where((d) => d.finished == maximum).toList(growable: false);
  }

  ({
    int current,
    int previous,
    InsightsRange currentRange,
    InsightsRange previousRange,
  })?
  get comparison {
    final pair = request.comparison;
    if (pair == null) return null;
    final prior = within(pair.previous);
    if (prior.every((d) => d.finished == 0 && d.planned == 0)) return null;
    return (
      current: within(pair.current).fold(0, (sum, d) => sum + d.finished),
      previous: prior.fold(0, (sum, d) => sum + d.finished),
      currentRange: pair.current,
      previousRange: pair.previous,
    );
  }
}
