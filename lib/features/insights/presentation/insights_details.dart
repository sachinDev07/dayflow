import 'package:material_ui/material_ui.dart';

import '../../tasks/presentation/date_labels.dart';
import '../domain/insights_report.dart';

Future<void> showInsightsDefinitions(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('How Insights are counted'),
    content: const SingleChildScrollView(
      child: Text(
        'Progress and pending counts use the scheduled dates of your tasks, through the selected day or today. A day with no scheduled tasks has no completion percentage.\n\n'
        'Finished counts, active days and category charts use the day you actually completed each task, in your current timezone. Category shares measure task counts.\n\n'
        'Average completion is the average daily percentage across days with scheduled tasks. Future days are left open.\n\n'
        'Comparisons use matching complete calendar days in the previous period. The current unfinished day is excluded.\n\n'
        'These views reflect your saved tasks now. Moving, reopening or deleting tasks can change earlier results. Categories reflect their current names and assignments.',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Got it'),
      ),
    ],
  ),
);

Future<void> showInsightsData(
  BuildContext context,
  InsightsReport report,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) {
    final days = report.days
        .where((d) => report.request.chartRange.contains(d.date))
        .toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Insights data',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close Insights data',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: days.length + report.categories.length + 1,
                itemBuilder: (context, index) {
                  if (index < days.length) {
                    final d = days[index];
                    final future = d.date.compareTo(report.request.today) > 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dateLabel(context, d.date),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            future
                                ? 'Upcoming day'
                                : '${d.finished} finished · ${d.done}/${d.planned} scheduled tasks complete · ${d.rate == null ? 'No rate' : '${(d.rate! * 100).round()}%'}',
                          ),
                        ],
                      ),
                    );
                  }
                  if (index == days.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Categories · tasks finished in the selected period',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    );
                  }
                  final c = report.categories[index - days.length - 1];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(c.label),
                    trailing: Text('${c.count}'),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  },
);
