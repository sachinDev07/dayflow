import '../../../core/utils/local_date.dart';
import '../../../database/daos/insights_dao.dart';
import '../domain/insights_range.dart';
import '../domain/insights_report.dart';
import '../domain/insights_repository.dart';

final class SqliteInsightsRepository implements InsightsRepository {
  SqliteInsightsRepository(this._dao);
  final InsightsDao _dao;
  @override
  Stream<InsightsReport> watch(InsightsRequest request) =>
      _dao.watch(request).map((rows) {
        final planned = <LocalDate, int>{},
            done = <LocalDate, int>{},
            finished = <LocalDate, int>{};
        final categories = <String?, InsightsCategory>{};
        for (final row in rows) {
          final dayValue = row.readNullable<String>('day');
          if (dayValue == null) continue;
          final day = LocalDate.parse(dayValue);
          if (row.read<int>('kind') == 0) {
            planned[day] = row.read<int>('planned');
            done[day] = row.read<int>('done');
          } else {
            final count = row.read<int>('finished');
            finished.update(
              day,
              (value) => value + count,
              ifAbsent: () => count,
            );
            if (!request.range.contains(day)) continue;
            final id = row.readNullable<String>('category_id');
            categories[id] = InsightsCategory(
              id: id,
              name: row.readNullable<String>('name') ?? 'Uncategorized',
              color: row.readNullable<int>('color') ?? 0xA0A0B8,
              archived: row.read<int>('archived') != 0,
              count: count + (categories[id]?.count ?? 0),
            );
          }
        }
        final ordered = categories.values.toList()
          ..sort((a, b) {
            final byCount = b.count.compareTo(a.count);
            if (byCount != 0) return byCount;
            final byName = a.name.compareTo(b.name);
            return byName != 0 ? byName : (a.id ?? '').compareTo(b.id ?? '');
          });
        return InsightsReport(
          request: request,
          days: request.queryRange.days
              .map(
                (date) => InsightsDay(
                  date,
                  planned: planned[date] ?? 0,
                  done: done[date] ?? 0,
                  finished: finished[date] ?? 0,
                ),
              )
              .toList(growable: false),
          categories: ordered,
        );
      });
}
