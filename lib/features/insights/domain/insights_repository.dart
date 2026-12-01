import 'insights_range.dart';
import 'insights_report.dart';

abstract interface class InsightsRepository {
  Stream<InsightsReport> watch(InsightsRequest request);
}
