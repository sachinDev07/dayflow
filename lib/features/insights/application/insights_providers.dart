import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/daos/insights_dao.dart';
import '../../../database/database_providers.dart';
import '../data/sqlite_insights_repository.dart';
import '../domain/insights_range.dart';
import '../domain/insights_report.dart';
import '../domain/insights_repository.dart';

final insightsRepositoryProvider = Provider<InsightsRepository>(
  (ref) =>
      SqliteInsightsRepository(InsightsDao(ref.watch(appDatabaseProvider))),
);
final insightsProvider = StreamProvider.autoDispose
    .family<InsightsReport, InsightsRequest>(
      (ref, request) => ref.watch(insightsRepositoryProvider).watch(request),
    );
