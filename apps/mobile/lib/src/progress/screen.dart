import '../wellness/sync.dart';
import 'dart:convert';

import 'package:drift/drift.dart' show BooleanExpressionOperators;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:go_router/go_router.dart';
import 'package:file_selector/file_selector.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';
import '../providers.dart';
import '../nutrition/food.dart';
import '../nutrition/screen.dart' show BrandMark;
import '../services/notification_service.dart';
import 'model.dart';
import '../health/controller.dart';
import '../health/data.dart' as health;
part 'chart.dart';
part 'records.dart';
part 'forms.dart';

const green = Color(0xff24854d),
    blue = Color(0xff367ab4),
    muted = Color(0xff68766d);
const titleStyle = TextStyle(
  fontWeight: FontWeight.w800,
  fontSize: 16,
  letterSpacing: -.4,
);
final progressRecordsProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.progressRecords).watch();
});

final progressFoodsProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.localFoodLogs).watch();
});
final progressQueueProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.syncOutbox).watch();
});

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key, required this.onProfile});
  final void Function(WidgetRef) onProfile;
  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  bool sample = false;
  int weeks = 8;
  DateTime? chartEnd;
  String trend = '7-day average';
  AppDatabase get db => ref.read(databaseProvider);
  void message(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> refresh() async {
    try {
      await ref.read(nutritionSyncProvider)(DateTime.now());
      message('Progress synced');
    } catch (_) {
      message('Offline · showing saved records');
    }
  }

  Future<void> open(String kind) =>
      Navigator.of(context)
          .push<void>(MaterialPageRoute(builder: (_) => _Records(kind: kind)));
  @override
  Widget build(BuildContext context) {
    final rows = ref.watch(progressRecordsProvider),
        weights = ref.watch(progressWeightsProvider);
    if (rows.hasError || weights.hasError) {
      return const Center(child: Text('Could not open saved progress.'));
    }
    if (!rows.hasValue || !weights.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }
    final now = calendar(DateTime.now());
    final device = ref.watch(healthRowsProvider).value ?? [],
        trainingCache =
            ref.watch(healthSettingsProvider).value?['training'] ?? {};
    final composition = [...rows.requireValue];
    // Date-only measurements can match a scale import. Prefer manually recorded details.
    final seenFat = <String, List<num>>{};
    for (final record in composition.where((r) => r.kind == 'composition')) {
      final value = jsonDecode(record.document)['bodyFatPct'] as num?;
      if (value != null) (seenFat[record.day] ??= []).add(value);
    }
    bool newReading(String day, num value) {
      final seen = seenFat[day] ??= [];
      if (seen.any((prior) => (prior - value).abs() < .005)) return false;
      seen.add(value);
      return true;
    }

    for (final r in device.where((r) => r.metric == 'bodyFat')) {
      final t = health.at(r.startMs);
      if (!newReading(health.dateKey(t), r.amount)) continue;
      composition.add(
        ProgressRecord(
          id: 'device/${r.externalId}',
          kind: 'composition',
          day: health.dateKey(t),
          revision: 0,
          document: jsonEncode({
            'method': 'Device import',
            'source': r.source,
            'bodyFatPct': r.amount,
            '_recordedAt': t.toUtc().toIso8601String(),
          }),
        ),
      );
    }
    for (final m in health.cachedRecords(trainingCache, 'measurement')) {
      if (m['fat_percent'] != null && newReading(m['date'], m['fat_percent'])) {
        composition.add(
          ProgressRecord(
            id: 'hevy/${m['date']}',
            kind: 'composition',
            day: m['date'],
            revision: 0,
            document: jsonEncode({
              'method': 'Hevy',
              'bodyFatPct': m['fat_percent'],
              'weightKg': m['weight_kg'],
            }),
          ),
        );
      }
    }
    final data = sample
        ? ProgressData.sample(now)
        : ProgressData(
            health.combinedWeights(weights.requireValue, device, trainingCache),
            composition,
            now,
            foods: ref.watch(progressFoodsProvider).value ?? [],
            queue: ref.watch(progressQueueProvider).value ?? [],
          );
    final kg = rows.requireValue.any(
          (r) =>
              r.id == 'weight-unit' && jsonDecode(r.document)['unit'] == 'kg',
        ),
        factor = kg ? 1.0 : 2.20462262,
        unit = kg ? 'kg' : 'lb';
    final last = data.weights.lastOrNull?.kilograms,
        first = data.weights.firstOrNull?.kilograms,
        cur = data.weightMean(7),
        prior = data.weightMean(7, ago: 7),
        change = cur == null || prior == null ? null : cur - prior;
    final bf = data.latest('composition', 'bodyFatPct')?['bodyFatPct'] as num?;
    final fatRows = data
        .kind('composition')
        .map((e) => jsonDecode(e.document)['bodyFatPct'])
        .whereType<num>()
        .toList();
    final streak = data.streak, bars = data.weeklyAdherence;
    final wk = data
        .kind('checkin')
        .where((r) => r.day.compareTo(dayKey(shift(now, -6))) >= 0)
        .map((r) => jsonDecode(r.document))
        .where((v) => v['workoutsPlanned'] != null)
        .firstOrNull;
    final weekStart = DateTime.now();
    final cut = DateTime(weekStart.year, weekStart.month, weekStart.day - 6);
    final imported = sample
        ? <health.TrainingSession>[]
        : health
              .sessions(device, trainingCache,gps:ref.watch(wellnessHistoryProvider).gps)
              .where(
                (s) =>
                    s.start >= cut.millisecondsSinceEpoch &&
                    s.start <= weekStart.millisecondsSinceEpoch,
              )
              .toList();
    final planned = wk?['workoutsPlanned'] as int?,
        done = imported.isEmpty
            ? (wk?['workoutsCompleted'] as int?)
            : imported.length;
    final end = chartEnd ?? now;
    final series = data.trend(weeks, trend, ending: end);
    Widget stat(
      String label,
      IconData icon,
      Color color,
      String value,
      String suffix,
      String detail,
      String category,
    ) => _Stat(
      label: label,
      icon: icon,
      color: color,
      value: value,
      suffix: suffix,
      detail: detail,
      onTap: sample ? null : () => open(category),
    );
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Row(
              children: [
                const Expanded(child: BrandMark()),
                IconButton(
                  tooltip: 'Meal reminders',
                  icon: const Icon(Icons.notifications_none_rounded),
                  onPressed: () => context.go(
                    '/planner?settings=reminders&tap=${DateTime.now().millisecondsSinceEpoch}',
                  ),
                ),
                IconButton(
                  tooltip: 'Account',
                  icon: const CircleAvatar(
                    radius: 15,
                    backgroundColor: Color(0xffe4f3e9),
                    child: Icon(
                      Icons.person_outline_rounded,
                      color: green,
                      size: 20,
                    ),
                  ),
                  onPressed: () => widget.onProfile(ref),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Progress',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => sample = !sample),
                  child: Text(sample ? 'My progress' : 'View sample'),
                ),
              ],
            ),
            Text(
              sample
                  ? 'Sample progress · read-only preview'
                  : 'Track your journey, see your trends, and stay motivated.',
              style: const TextStyle(color: muted, fontSize: 13),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: stat(
                    'Current Weight',
                    Icons.monitor_weight_outlined,
                    green,
                    number(last == null ? null : last * factor),
                    unit,
                    last == null
                        ? 'Log a weigh-in'
                        : '${signed((last - first!) * factor)} $unit from start',
                    'Weight history',
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: stat(
                    'Weekly Change',
                    Icons.trending_up_rounded,
                    blue,
                    signed(change == null ? null : change * factor),
                    unit,
                    change == null
                        ? 'Two weeks of weights'
                        : '${signed(change / prior! * 100)}% vs. last week',
                    'Weight history',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: stat(
                    'Body Fat',
                    Icons.accessibility_new_outlined,
                    const Color(0xff9b64aa),
                    number(bf),
                    '%',
                    fatRows.length < 2
                        ? 'Body composition'
                        : '${signed(fatRows.first - fatRows.last)} pts from start',
                    'Measurements',
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: stat(
                    'Streak / Adherence',
                    Icons.local_fire_department_outlined,
                    const Color(0xffcd8143),
                    streak?.toString() ?? '—',
                    'days',
                    bars.last == null
                        ? 'Complete diary days'
                        : '${bars.last!.round()}% this week',
                    'Diary completeness',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Weight Trend', style: titleStyle),
                      ),
                      _Menu<int>(
                        value: weeks,
                        options: {
                          for (final w in [4, 8, 12, 26, 52]) w: '$w Weeks',
                        },
                        onChange: (w) => setState(() => weeks = w),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final d = await showDatePicker(
                              context: context,
                              initialDate: end,
                              firstDate: DateTime(1900),
                              lastDate: DateTime.now(),
                            );
                            if (d != null && mounted) {
                              setState(() => chartEnd = calendar(d));
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              end == now
                                  ? 'Last $weeks weeks'
                                  : 'Through ${DateFormat.yMMMd().format(end)}',
                              style: const TextStyle(
                                color: muted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                      _Menu<String>(
                        plain: true,
                        value: trend,
                        options: {
                          for (final s in [
                            'Weigh-ins',
                            '7-day average',
                            '14-day average',
                            'Weekly average',
                          ])
                            s: s,
                        },
                        onChange: (s) => setState(() => trend = s),
                      ),
                    ],
                  ),
                  if (series.isEmpty)
                    _Empty(
                      data.weights.isEmpty
                          ? 'Your first weigh-in starts this chart.'
                          : 'No weigh-ins in this date range.',
                      onTap: sample ? null : () => open('Weight history'),
                      action: 'Log weight',
                    )
                  else
                    _WeightChart(
                      points: series,
                      today: end,
                      weeks: weeks,
                      unit: unit,
                      factor: factor,
                      goal: data.latest('goal')?['targetKg'],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 11),
            _Panel(
              onTap: sample ? null : () => open('Measurements'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Body Composition', style: titleStyle),
                  const SizedBox(height: 10),
                  _Composition(data: data, unit: unit, factor: factor),
                ],
              ),
            ),
            const SizedBox(height: 11),
            _Panel(
              onTap: sample ? null : () => open('Diary completeness'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Nutrition Adherence', style: titleStyle),
                      ),
                      if (bars.last != null)
                        Text(
                          '${bars.last!.round()}%',
                          style: const TextStyle(
                            color: green,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                  const Text(
                    'Last 8 weeks',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  _Bars(values: bars, today: now),
                ],
              ),
            ),
            const SizedBox(height: 11),
            _Panel(
              onTap: sample ? null : () => open('Weekly check-ins'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Workout Consistency', style: titleStyle),
                  const SizedBox(height: 9),
                  Text(
                    planned == null
                        ? imported.isNotEmpty
                              ? '$done imported workouts this week.'
                              : 'Record workouts in your weekly check-in.'
                        : '$done of $planned planned workouts completed',
                  ),
                  if (planned != null && planned > 0) ...[
                    const SizedBox(height: 8),
                    _Bar(value: done! / planned, color: green),
                    Text(
                      '${(100 * done / planned).round()}% this week',
                      style: const TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ],
              ),
            ),
            if (!sample) ...[
              const SizedBox(height: 16),
              for (final entry in {
                'Weight history': Icons.monitor_weight_outlined,
                'Measurements': Icons.straighten,
                'Photos & reports': Icons.photo_library_outlined,
                'Diary completeness': Icons.fact_check_outlined,
                'Weekly check-ins': Icons.event_note_outlined,
                'Goals & coaching': Icons.flag_outlined,
              }.entries)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 5),
                  leading: Icon(entry.value, color: green),
                  title: Text(entry.key),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => open(entry.key),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: child,
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.icon,
    required this.color,
    required this.value,
    required this.suffix,
    required this.detail,
    this.onTap,
  });
  final String label, value, suffix, detail;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => _Panel(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 17, color: color),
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
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            text: value,
            children: [
              TextSpan(
                text: ' $suffix',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -.6,
          ),
        ),
        Text(detail, style: const TextStyle(fontSize: 11, color: muted)),
      ],
    ),
  );
}

class _Menu<T> extends StatelessWidget {
  const _Menu({
    required this.value,
    required this.options,
    required this.onChange,
    this.plain = false,
  });
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChange;
  final bool plain;
  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
    tooltip: 'Choose ${options[value]}',
    onSelected: onChange,
    itemBuilder: (_) => [
      for (final e in options.entries)
        PopupMenuItem(value: e.key, child: Text(e.value)),
    ],
    child: Container(
      padding: EdgeInsets.symmetric(horizontal: plain ? 0 : 8, vertical: 4),
      decoration: plain
          ? null
          : BoxDecoration(
              border: Border.all(
                color: Theme.of(context).dividerColor.withValues(alpha: .2),
              ),
              borderRadius: BorderRadius.circular(7),
            ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            options[value]!,
            style: TextStyle(
              fontSize: plain ? 11 : 12,
              color: plain ? muted : null,
            ),
          ),
          Icon(Icons.keyboard_arrow_down, size: plain ? 14 : 16),
        ],
      ),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.message, {this.onTap, this.action});
  final String message;
  final VoidCallback? onTap;
  final String? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: muted, fontSize: 13),
          ),
        ),
        if (onTap != null) TextButton(onPressed: onTap, child: Text(action!)),
      ],
    ),
  );
}
