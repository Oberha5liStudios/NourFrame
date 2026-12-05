import 'dart:math' as math;

import '../database/app_database.dart';
import '../nutrition/food.dart';

const metricNames = {
  'steps': 'Steps',
  'distance': 'Distance',
  'activeEnergy': 'Active energy',
  'workouts': 'Exercise sessions',
  'weight': 'Weight',
  'bodyFat': 'Body fat',
  'sleep': 'Sleep',
  'restingHeartRate': 'Resting heart rate',
  'heartRate': 'Heart rate',
};
String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime at(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);
String compact(num n) => n.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
String metricValue(String metric, num? v) {
  if (v == null) return '—';
  return switch (metric) {
    'steps' => '${v.round()}',
    'distance' => '${compact(v / 1000)} km',
    'activeEnergy' => '${v.round()} kcal',
    'sleep' => '${v.round() ~/ 60}h ${v.round() % 60}m',
    'workouts' => '${v.round()} min',
    'weight' => '${compact(v)} kg',
    'bodyFat' => '${compact(v)}%',
    'heartRate' || 'restingHeartRate' => '${v.round()} bpm',
    _ => compact(v),
  };
}

int unionMillis(List<(int, int)> intervals) {
  intervals.sort((a, b) => a.$1.compareTo(b.$1));
  int? end;
  var sum = 0;
  for (final (a, b) in intervals) {
    if (b <= a) continue;
    sum += math.max(0, b - math.max(a, end ?? a));
    end = math.max(end ?? b, b);
  }
  return sum;
}

class ActivityDays {
  ActivityDays(List<HealthSample> samples, {DateTime? since, DateTime? until}) {
    final periods = <String, Map<String, List<(int, int)>>>{},
        origins = <String, Map<String, Set<String>>>{};
    final latest = <String, int>{};
    final earliest = since?.millisecondsSinceEpoch ?? 0,
        finish = (until ?? DateTime.now()).millisecondsSinceEpoch;
    for (final s in samples) {
      final start = math.max(earliest, s.startMs),
          end = math.min(finish, s.endMs);
      if (end < start || s.startMs >= finish) continue;
      void origin(String day) =>
          (origins[day] ??= {}).putIfAbsent(s.metric, () => {}).add(s.source);
      if (s.metric == 'sleep' || s.metric == 'workouts') {
        for (var begin = start; begin < end;) {
          final d = at(begin),
              midnight = DateTime(
                d.year,
                d.month,
                d.day + 1,
              ).millisecondsSinceEpoch,
              stop = math.min(end, midnight),
              key = dateKey(d);
          ((periods[key] ??= {})[s.metric] ??= []).add((begin, stop));
          origin(key);
          begin = stop;
        }
      } else {
        final key = dateKey(at(s.startMs)), k = '$key/${s.metric}';
        if ((latest[k] ?? -1) <= s.startMs) {
          (values[key] ??= {})[s.metric] = s.amount;
          latest[k] = s.startMs;
          (origins[key] ??= {})[s.metric] = {s.source};
        }
      }
    }
    for (final day in periods.entries) {
      for (final m in day.value.entries) {
        (values[day.key] ??= {})[m.key] = unionMillis(m.value) / 60000;
      }
    }
    for (final day in values.entries) {
      for (final m in day.value.entries) {
        final source = origins[day.key]![m.key]!.toList()..sort();
        final label = source.join(', ');
        mirror.add({
          'day': day.key,
          'metric': m.key,
          'value': m.value,
          'source': label.length <= 220 ? label : 'Multiple device sources',
        });
      }
    }
  }
  final values = <String, Map<String, double>>{}, mirror = <Json>[];
}

List<Json> cachedRecords(Json cache, String kind) =>
    (cache['records'] as List? ?? [])
        .where((r) => r['kind'] == kind)
        .map((r) => Map<String, dynamic>.from(r['document']))
        .toList();

class TrainingSession {
  const TrainingSession(
    this.title,
    this.start,
    this.end,
    this.source, {
    this.workout,
    this.activeMs,
  });
  final String title, source;
  final int start, end;
  final Json? workout;
  final int? activeMs;
  int get durationMs => activeMs ?? end - start;
  double? get volume {
    double total = 0;
    bool known = false;
    for (final ex in workout?['exercises'] ?? []) {
      for (final s in ex['sets'] ?? []) {
        if ((s['weight_kg'] ?? 0) > 0 && s['reps'] != null) {
          total += s['weight_kg'] * s['reps'];
          known = true;
        }
      }
    }
    return known ? total : null;
  }
}

List<TrainingSession> sessions(
  List<HealthSample> rows,
  Json cache, {
  Iterable<TrainingSession> gps = const [],
}) {
  final result = <TrainingSession>[];
  for (final w in cachedRecords(cache, 'workout')) {
    final start = DateTime.parse(w['start_time']).millisecondsSinceEpoch,
        end = DateTime.parse(w['end_time']).millisecondsSinceEpoch;
    result.add(TrainingSession(w['title'], start, end, 'Hevy', workout: w));
  }
  bool overlaps(TrainingSession session, int start, int end) {
    final overlap = math.min(session.end, end) - math.max(session.start, start);
    return overlap > 0 &&
        overlap >= .7 * math.min(end - start, session.end - session.start);
  }

  final walkingExercise = RegExp(
    r'^(walk|walking)( \(.*\))?$',
    caseSensitive: false,
  );
  final hevyWalks = result.where((session) {
    final exercises = session.workout?['exercises'] as List? ?? [];
    return exercises.isNotEmpty &&
        exercises.every(
          (exercise) => walkingExercise.hasMatch(
            (exercise['title'] as String? ?? '').trim(),
          ),
        );
  }).toList();
  for (final walk in gps) {
    if (!hevyWalks.any((session) => overlaps(session, walk.start, walk.end))) {
      result.add(walk);
    }
  }
  final device = rows.where((s) => s.metric == 'workouts').toList()
    ..sort(
      (a, b) => a.startMs.compareTo(b.startMs) != 0
          ? a.startMs.compareTo(b.startMs)
          : a.source.compareTo(b.source),
    );
  for (final s in device) {
    final duration = s.endMs - s.startMs;
    if (duration <= 0) continue;
    final couldBeWalk = !const {
      'Strength training',
      'Running',
      'Cycling',
    }.contains(s.label);
    if (result.any(
      (session) =>
          (session.source != 'NourFrame GPS' || couldBeWalk) &&
          overlaps(session, s.startMs, s.endMs),
    )) {
      continue;
    }
    result.add(
      TrainingSession(
        s.label.isEmpty ? 'Exercise' : s.label,
        s.startMs,
        s.endMs,
        s.source,
      ),
    );
  }
  return result..sort((a, b) => b.start.compareTo(a.start));
}

List<LocalWeighIn> combinedWeights(
  List<LocalWeighIn> manual,
  List<HealthSample> samples,
  Json hevy,
) {
  final out = [...manual];
  void add(int ms, double kg, String id, String source) {
    if (!kg.isFinite || kg <= 0) return;
    if (out.any(
      (w) =>
          (w.measuredAt.millisecondsSinceEpoch - ms).abs() <= 120000 &&
          (w.kilograms - kg).abs() < .05,
    )) {
      return;
    }
    out.add(
      LocalWeighIn(
        id: id,
        revision: 0,
        measuredAt: at(ms),
        kilograms: kg,
        note: source,
      ),
    );
  }

  for (final s in samples.where((s) => s.metric == 'weight')) {
    add(s.startMs, s.amount, 'device/${s.externalId}', s.source);
  }
  for (final v in cachedRecords(hevy, 'measurement')) {
    final kg = v['weight_kg'] as num?;
    if (kg == null) continue;
    final day = v['date'] as String;
    if (out.any(
      (w) =>
          dateKey(w.measuredAt.toLocal()) == day &&
          (w.kilograms - kg).abs() < .05,
    )) {
      continue;
    }
    add(
      DateTime.parse(day).millisecondsSinceEpoch,
      kg.toDouble(),
      'hevy/$day',
      'Hevy',
    );
  }
  return out..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));
}
