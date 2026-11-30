import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/daos/calendar_dao.dart';
import '../../../database/database_providers.dart';
import '../data/sqlite_calendar_repository.dart';
import '../domain/calendar_month.dart';
import '../domain/calendar_repository.dart';

final calendarRepositoryProvider = Provider<CalendarRepository>(
  (ref) =>
      SqliteCalendarRepository(CalendarDao(ref.watch(appDatabaseProvider))),
);

final calendarMonthProvider = StreamProvider.autoDispose
    .family<List<CalendarDaySummary>, CalendarMonth>(
      (ref, month) => ref.watch(calendarRepositoryProvider).watchMonth(month),
    );
