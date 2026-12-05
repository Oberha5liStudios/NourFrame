import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../health/controller.dart';
import '../health/data.dart';
import '../providers.dart';
import 'model.dart';
import 'routine.dart';
import 'sync.dart';
import 'walk_screen.dart' show stat;

class ActivityTrends extends ConsumerStatefulWidget {
  const ActivityTrends({super.key});
  @override
  ConsumerState<ActivityTrends> createState() => _TrendsState();
}

class _TrendsState extends ConsumerState<ActivityTrends> {
  int period = 7;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now(),
        days = [
          for (int i = 0; i < period; i++)
            DateTime(now.year, now.month, now.day - i),
        ];
    final history = ref.watch(wellnessHistoryProvider),
        records = ref.watch(healthRowsProvider).value ?? [],
        activity = ActivityDays(records),
        goals = history.goals;
    final current = WalkPeriod(history, now, period),
        previous = WalkPeriod(
          history,
          DateTime(now.year, now.month, now.day - period),
          period,
        );
    final weights = combinedWeights(
      ref.watch(progressWeightsProvider).value ?? [],
      records,
      ref.watch(healthSettingsProvider).value?['training'] ?? {},
    );
    final weightDays = {
      for (final w in weights) dateKey(w.measuredAt.toLocal()): w.kilograms,
    };
    final steps = [
      for (final day in days)
        if (activity.values[dateKey(day)]?['steps'] != null)
          activity.values[dateKey(day)]!['steps']!,
    ];
    final goal = goals['steps'] as int;
    return Scaffold(
      appBar: AppBar(title: const Text('Activity trends')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 7, label: Text('7 days')),
              ButtonSegment(value: 28, label: Text('28 days')),
            ],
            selected: {period},
            onSelectionChanged: (v) => setState(() => period = v.first),
          ),
          const SizedBox(height: 12),
          Panel([
            heading('GPS walking'),
            Text(
              '${DateFormat.MMMd().format(days.last)} – ${DateFormat.MMMd().format(now)}',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 20,
              runSpacing: 10,
              children: [
                stat('Walks', '${current.count}'),
                stat('Distance', distance(current.meters)),
                stat('Active time', elapsed(current.activeMs)),
                stat('Average pace', pace(current.meters, current.activeMs)),
              ],
            ),
            const Divider(),
            Text(
              'Previous $period days · ${previous.count} walks · ${distance(previous.meters)}',
            ),
            TextButton(
              onPressed: () => editGoals(context, ref, field: 'walkMinutes'),
              child: Text('Walking goal · ${goals['walkMinutes']} min'),
            ),
          ]),
          Panel([
            heading('Daily steps'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                stat(
                  'Average',
                  steps.isEmpty
                      ? '—'
                      : '${(steps.reduce((a, b) => a + b) / steps.length).round()}',
                ),
                stat(
                  'Goal reached',
                  '${steps.where((s) => s >= goal).length} / ${steps.length} measured days',
                ),
              ],
            ),
            TextButton(
              onPressed: () => editGoals(context, ref, field: 'steps'),
              child: Text('Step goal · $goal'),
            ),
          ]),
          Panel([
            heading('Steps and weight'),
            if (days.every(
              (d) =>
                  !weightDays.containsKey(dateKey(d)) &&
                  activity.values[dateKey(d)]?['steps'] == null,
            ))
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Import steps or log a weigh-in to compare days.'),
              )
            else
              Table(
                columnWidths: const {0: FlexColumnWidth(1.1)},
                children: [
                  const TableRow(
                    children: [Text('Day'), Text('Steps'), Text('Weight')],
                  ),
                  for (final d in days)
                    if (weightDays.containsKey(dateKey(d)) ||
                        activity.values[dateKey(d)]?['steps'] != null)
                      TableRow(
                        children: [
                          Text(DateFormat.MMMd().format(d)),
                          Text(
                            metricValue(
                              'steps',
                              activity.values[dateKey(d)]?['steps'],
                            ),
                          ),
                          Text(metricValue('weight', weightDays[dateKey(d)])),
                        ],
                      ),
                ],
              ),
          ]),
        ],
      ),
    );
  }
}
