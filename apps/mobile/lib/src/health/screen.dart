import 'package:go_router/go_router.dart';
import '../wellness/sync.dart';
import '../wellness/walk.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:dio/dio.dart' show DioException;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../nutrition/food.dart';
import '../providers.dart' show progressWeightsProvider;
import '../nutrition/screen.dart' show BrandMark, leaf;
import 'controller.dart';
import 'data.dart';
part 'connections.dart';

class HealthScreen extends ConsumerStatefulWidget {
  const HealthScreen({super.key, required this.onProfile});
  final void Function(WidgetRef) onProfile;
  @override
  ConsumerState<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends ConsumerState<HealthScreen> {
  DateTime day = DateTime.now();
  String chart = 'steps';
  bool loading = false;
  void connections({bool training = false}) => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => ConnectionsPage(training: training)),
  );
  Future<void> refresh() async {
    setState(() => loading = true);
    try {
      final h = ref.read(healthProvider);
      await h.read();
      await h.loadHevy();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Device data is saved. The server is unavailable.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(healthSettingsProvider).value ?? {},
        rows = ref.watch(healthRowsProvider).value ?? [],
        config = settings['config'] ?? {},
        cache = settings['training'] ?? {},
        hevy = settings['hevy'] ?? {};
    final selected = (config['categories'] as List? ?? []),
        name = Platform.isIOS ? 'Apple Health' : 'Health Connect',
        today = DateTime.now(),
        key = dateKey(day),
        days = ActivityDays(rows),
        values = days.values[key] ?? {};
    final all = sessions(rows, cache,gps:ref.watch(wellnessHistoryProvider).gps),
        training = all.where((s) => dateKey(at(s.start)) == key).toList();
    final color = Theme.of(context).colorScheme;
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 5, 16, 24),
          children: [
            Row(
              children: [
                const Expanded(child: BrandMark()),
                IconButton(
                  tooltip: 'Manage connections',
                  onPressed: connections,
                  icon: const Icon(Icons.link_rounded),
                ),
                IconButton(
                  tooltip: 'Account',
                  onPressed: () => widget.onProfile(ref),
                  icon: const CircleAvatar(
                    radius: 15,
                    backgroundColor: Color(0xffe4f3e9),
                    child: Icon(Icons.person_outline, color: leaf, size: 20),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Health',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Previous day',
                  onPressed:
                      day.isAfter(
                        DateTime(today.year, today.month, today.day - 27),
                      )
                      ? () => setState(
                          () =>
                              day = DateTime(day.year, day.month, day.day - 1),
                        )
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(DateFormat.MMMd().format(day)),
                IconButton(
                  tooltip: 'Next day',
                  onPressed: key != dateKey(today)
                      ? () => setState(
                          () =>
                              day = DateTime(day.year, day.month, day.day + 1),
                        )
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Padding(padding:const EdgeInsets.only(bottom:8),child:Wrap(spacing:8,runSpacing:3,children:[
              ListenableBuilder(listenable:ref.watch(recorderProvider),builder:(ctx,_)=>FilledButton.tonalIcon(onPressed:()=>ctx.go('/health/walks'),icon:const Icon(Icons.directions_walk),label:Text(ref.read(recorderProvider).hasWalk?'Current walk':'Walks'))),
              OutlinedButton(onPressed:()=>context.go('/health/routine'),child:const Text('Daily routine')),
              TextButton(onPressed:()=>context.go('/health/trends'),child:const Text('Activity trends')),
            ])),
            if (selected.isEmpty)
              _Section(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.favorite_border_rounded, color: leaf),
                        const SizedBox(width: 8),
                        Expanded(child: Text('Connect $name', style: _heading)),
                      ],
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Choose what to import from your phone, watch or smart scale.',
                    ),
                    const SizedBox(height: 9),
                    FilledButton(
                      onPressed: connections,
                      child: const Text('Choose health data'),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    'Steps',
                    Icons.directions_walk_rounded,
                    leaf,
                    metricValue('steps', values['steps']),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Metric(
                    'Active energy',
                    Icons.local_fire_department_outlined,
                    const Color(0xffb96a2d),
                    metricValue('activeEnergy', values['activeEnergy']),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    'Sleep',
                    Icons.bedtime_outlined,
                    const Color(0xff7766ae),
                    metricValue('sleep', values['sleep']),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Metric(
                    'Resting heart rate',
                    Icons.favorite_border,
                    const Color(0xffb45c65),
                    metricValue('restingHeartRate', values['restingHeartRate']),
                  ),
                ),
              ],
            ),
            _Section(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Activity & recovery', style: _heading),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Chart metric',
                        onSelected: (s) => setState(() => chart = s),
                        itemBuilder: (_) => [
                          for (final s in [
                            'steps',
                            'distance',
                            'activeEnergy',
                            'sleep',
                            'restingHeartRate',
                            'heartRate',
                          ])
                            PopupMenuItem(
                              value: s,
                              child: Text(metricNames[s]!),
                            ),
                        ],
                        child: Row(
                          children: [
                            Text(
                              metricNames[chart]!,
                              style: const TextStyle(
                                fontSize: 13,
                                color: leaf,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Icon(
                              Icons.expand_more,
                              size: 17,
                              color: leaf,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _HistoryBars(day: day, metric: chart, data: days),
                  const Divider(),
                  Wrap(
                    spacing: 18,
                    runSpacing: 6,
                    children: [
                      Text(
                        'Distance  ${metricValue('distance', values['distance'])}',
                      ),
                      Text(
                        'Heart rate  ${metricValue('heartRate', values['heartRate'])}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _Section(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(child: Text('Training', style: _heading)),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const _TrainingPage(),
                          ),
                        ),
                        child: const Text('History'),
                      ),
                    ],
                  ),
                  if (training.isEmpty)
                    Text(
                      'No workouts recorded for ${DateFormat.MMMd().format(day)}.',
                    )
                  else
                    for (final w in training) _workout(w),
                  if (hevy['connected'] != true)
                    TextButton.icon(
                      onPressed: () => connections(training: true),
                      icon: const Icon(Icons.link, size: 17),
                      label: const Text('Connect Hevy'),
                    ),
                ],
              ),
            ),
            if (selected.contains('weight') || selected.contains('bodyFat'))
              _Section(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Body measurements', style: _heading),
                    const SizedBox(height: 8),
                    Text(
                      'Weight  ${metricValue('weight', values['weight'])}    Body fat  ${metricValue('bodyFat', values['bodyFat'])}',
                    ),
                  ],
                ),
              ),
            if (selected.isNotEmpty)
              _Section(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Import details', style: _heading),
                    for (final k in selected)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(metricNames[k]!),
                        subtitle: Text(
                          (days.mirror
                                      .where(
                                        (d) =>
                                            d['day'] == key && d['metric'] == k,
                                      )
                                      .firstOrNull?['source'] ??
                                  config['coverage']?[k] ??
                                  'Ready')
                              .toString(),
                        ),
                      ),
                  ],
                ),
              ),
            OutlinedButton.icon(
              onPressed: connections,
              icon: const Icon(Icons.tune),
              label: const Text('Connections & privacy'),
            ),
            if (loading) LinearProgressIndicator(color: color.primary),
          ],
        ),
      ),
    );
  }
}

const _heading = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w800,
  letterSpacing: -.3,
);

class _Section extends StatelessWidget {
  const _Section({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: Padding(padding: const EdgeInsets.all(14), child: child),
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.icon, this.color, this.value);
  final String label, value;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => _Section(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}

class _HistoryBars extends StatelessWidget {
  const _HistoryBars({
    required this.day,
    required this.metric,
    required this.data,
  });
  final DateTime day;
  final String metric;
  final ActivityDays data;
  @override
  Widget build(BuildContext context) {
    final dates = List.generate(
      7,
      (i) => DateTime(day.year, day.month, day.day - 6 + i),
    );
    final values = dates.map((d) => data.values[dateKey(d)]?[metric]).toList(),
        max = values.whereType<double>().fold<double>(
          1,
          (a, b) => b > a ? b : a,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${DateFormat.MMMd().format(dates.first)} – ${DateFormat.MMMd().format(day)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 9),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Semantics(
                  label:
                      '${DateFormat.MMMd().format(dates[i])} ${metricValue(metric, values[i])}',
                  child: Column(
                    children: [
                      SizedBox(
                        height: 58,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: 19,
                            height: values[i] == null
                                ? 2
                                : 3 + 55 * values[i]! / max,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: values[i] == null
                                  ? Theme.of(context).dividerColor
                                        .withValues(alpha: .25)
                                  : leaf,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        DateFormat.E().format(dates[i]),
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (values.every((v) => v == null))
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'No readings in this week.',
              style: TextStyle(fontSize: 12),
            ),
          ),
      ],
    );
  }
}

Widget _workout(TrainingSession s) => ListTile(
  contentPadding: EdgeInsets.zero,
  leading: const Icon(Icons.fitness_center_rounded, color: leaf),
  title: Text(s.title),
  subtitle: Text(
    '${DateFormat.MMMd().format(at(s.start))} · ${(s.durationMs / 60000).round()} min · ${s.source}',
  ),
  trailing: s.volume == null ? null : Text('${compact(s.volume!)} kg'),
);

class _TrainingPage extends ConsumerWidget {
  const _TrainingPage();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cache = ref.watch(healthSettingsProvider).value?['training'] ?? {},
        rows = ref.watch(healthRowsProvider).value ?? [],
        sessionsList = sessions(rows, cache,gps:ref.watch(wellnessHistoryProvider).gps),
        exerciseRows = <String, List<Json>>{};
    final byDay = {
      for (final weight in combinedWeights(
        ref.watch(progressWeightsProvider).value ?? [],
        rows,
        cache,
      ))
        dateKey(weight.measuredAt.toLocal()): weight.kilograms,
    };
    for (final w
        in cachedRecords(cache, 'workout')..sort(
          (a, b) =>
              DateTime.parse(a['start_time'])
                  .compareTo(DateTime.parse(b['start_time'])),
        )) {
      for (final ex in w['exercises']) {
        final sets = (ex['sets'] as List)
            .where((s) => s['type'] != 'warmup')
            .toList();
        final loads =
            sets
                .where((s) => (s['weight_kg'] ?? 0) > 0 && (s['reps'] ?? 0) > 0)
                .map((s) => (s['weight_kg'] as num).toDouble())
                .toList()
              ..sort();
        final reps =
            sets
                .where((s) => s['reps'] != null)
                .map((s) => s['reps'] as num)
                .toList()
              ..sort();
        (exerciseRows[ex['exercise_template_id']] ??= []).add({
          'name': ex['title'],
          'date': w['start_time'],
          'load': loads.lastOrNull,
          'bodyWeight':
              byDay[dateKey(DateTime.parse(w['start_time']).toLocal())],
          'reps': reps.lastOrNull,
        });
      }
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Training history')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Workouts', style: _heading),
          if (sessionsList.isEmpty)
            const Text('Import workouts from your device or Hevy.'),
          for (final w in sessionsList)
            if (w.workout == null)
              _workout(w)
            else
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(w.title),
                subtitle: Text(
                  '${DateFormat.yMMMd().format(at(w.start))} · ${((w.end - w.start) / 60000).round()} min · Hevy',
                ),
                children: [
                  if (w.volume != null)
                    Text('Recorded load × reps  ${compact(w.volume!)} kg'),
                  for (final e in w.workout!['exercises'])
                    ListTile(
                      title: Text(e['title']),
                      subtitle: Text(
                        [
                          for (final s in e['sets'])
                            [
                              if (s['reps'] != null) '${s['reps']} reps',
                              if (s['weight_kg'] != null)
                                '${compact(s['weight_kg'])} kg',
                              if (s['duration_seconds'] != null)
                                '${s['duration_seconds']} s',
                              if (s['distance_meters'] != null)
                                '${s['distance_meters']} m',
                            ].join(' × '),
                        ].join('\n'),
                      ),
                    ),
                ],
              ),
          if (exerciseRows.isNotEmpty) ...[
            const Text('Strength progression', style: _heading),
            for (final entries in exerciseRows.values)
              ExpansionTile(
                title: Text(entries.last['name']),
                subtitle: Text(
                  'Best recorded load  ${_maximum(entries, 'load', 'kg')} · Most reps  ${_maximum(entries, 'reps', 'reps')}',
                ),
                children: [
                  for (final r in entries.reversed)
                    ListTile(
                      dense: true,
                      title: Text(
                        DateFormat.yMMMd().format(
                          DateTime.parse(r['date']).toLocal(),
                        ),
                      ),
                      subtitle: r['bodyWeight'] == null
                          ? null
                          : Text(
                              'Body weight that day  ${compact(r['bodyWeight'])} kg',
                            ),
                      trailing: Text(
                        '${r['load'] ?? '—'} kg · ${r['reps'] ?? '—'} max reps',
                      ),
                    ),
                ],
              ),
          ],
          for (final pair in [
            ('routine', 'Routines'),
            ('exercise', 'Exercise library'),
            ('measurement', 'Hevy body measurements'),
          ])
            if (cachedRecords(cache, pair.$1).isNotEmpty)
              ExpansionTile(
                title: Text(pair.$2),
                children: [
                  for (final item in cachedRecords(cache, pair.$1))
                    ListTile(
                      title: Text(item['title'] ?? item['date']),
                      subtitle: Text(
                        pair.$1 == 'routine'
                            ? [for (final e in item['exercises']) e['title']]
                                  .join(' · ')
                            : pair.$1 == 'exercise'
                            ? [
                                item['primary_muscle_group'],
                                item['equipment'],
                              ].whereType<String>().join(' · ')
                            : item.entries
                                  .where(
                                    (e) => e.key != 'date' && e.value != null,
                                  )
                                  .map(
                                    (e) =>
                                        '${e.key.replaceAll('_', ' ')}  ${e.value}',
                                  )
                                  .join('\n'),
                      ),
                    ),
                ],
              ),
        ],
      ),
    );
  }

  String _maximum(List<Json> rows, String key, String unit) {
    final v = rows.map((r) => r[key]).whereType<num>().toList()..sort();
    return v.isEmpty ? '—' : '${compact(v.last)} $unit';
  }
}
