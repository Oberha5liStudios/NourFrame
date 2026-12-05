import 'dart:convert';
import 'dart:math' as math;

import '../database/app_database.dart';
import '../nutrition/food.dart';

typedef Point = ({DateTime day, double kg});
DateTime calendar(DateTime d) => DateTime.utc(d.year, d.month, d.day);
String dayKey(DateTime d) => calendar(d).toIso8601String().substring(0, 10);
DateTime shift(DateTime d, int n) => calendar(d).add(Duration(days: n));
double? average(Iterable<num> values) => values.isEmpty
    ? null
    : values.fold<double>(0, (a, b) => a + b) / values.length;
String number(num? v, {int digits = 1}) =>
    v == null ? '—' : v.toStringAsFixed(digits);
String signed(num? v) => v == null ? '—' : '${v > 0 ? '+' : ''}${number(v)}';

int compareProgressRecords(ProgressRecord a, ProgressRecord b) {
  final byDate = b.day.compareTo(a.day);
  if (byDate != 0) return byDate;
  final at = jsonDecode(a.document)['_recordedAt'] as String? ?? '',
      bt = jsonDecode(b.document)['_recordedAt'] as String? ?? '';
  return bt.compareTo(at);
}

class ProgressData {
  ProgressData(
    this.weights,
    this.records,
    this.today, {
    this.foods = const [],
    this.queue = const [],
  });
  final List<LocalFoodLog> foods;
  final List<SyncOutboxData> queue;
  final List<LocalWeighIn> weights;
  final List<ProgressRecord> records;
  final DateTime today;
  List<ProgressRecord> kind(String kind) =>
      records.where((e) => e.kind == kind).toList()
        ..sort(compareProgressRecords);
  Json? latest(String k, [String? key]) {
    for (final r in kind(k)) {
      final v = jsonDecode(r.document) as Json;
      if (key == null || v[key] != null) return v;
    }
    return null;
  }

  Json get cache => latest('cache') ?? {};
  List<Json> get daily {
    final remote = {
      for (final d in (cache['daily'] as List? ?? []).cast<Json>())
        d['date'] as String: d,
    };
    final marks = {
      for (final r in kind('day')) r.day: jsonDecode(r.document) as Json,
    };
    final goals = kind('goal'), localTargets = kind('localTarget');
    final pending = <String>{};
    for (final q in queue) {
      final v = jsonDecode(q.payloadJson);
      if (q.operation == 'diary') pending.add(v['id']);
      if (q.operation == 'consumePlannedMeal') pending.add(v['idempotencyKey']);
      if (q.operation == 'planner' && v['input']?['logId'] != null) {
        pending.add(v['input']['logId']);
      }
    }
    final local = <String, List<Json>>{};
    for (final f in foods) {
      final day = dayKey(f.consumedAt.toLocal());
      if (!f.consumedAt.isAfter(DateTime.now()) &&
          (!remote.containsKey(day) || pending.contains(f.id))) {
        (local[day] ??= []).add(jsonDecode(f.nutrientsSnapshotJson));
      }
    }
    return [
      for (final day in {...remote.keys, ...local.keys, ...marks.keys})
        () {
          final base = remote[day] ?? {},
              mark = marks[day],
              complete = mark?['complete'] ?? base['complete'] ?? false;
          final parts = <Json>[
            if ((base['consumed'] ?? 0) > 0 ||
                base['nutrients']?['caloriesKcal'] != null)
              Map<String, dynamic>.from(base['nutrients']),
            ...local[day] ?? [],
          ];
          final cal = parts.map((p) => p['caloriesKcal']).toList();
          final kcal = cal.isEmpty
              ? (complete ? 0 : null)
              : cal.every((v) => v is num)
              ? cal.cast<num>().fold<double>(0, (a, b) => a + b)
              : null;
          final goal = goals
                  .where((r) => r.day.compareTo(day) <= 0)
                  .firstOrNull,
              target = localTargets
                  .where((r) => r.day.compareTo(day) <= 0)
                  .firstOrNull;
          final g = goal == null ? {} : jsonDecode(goal.document);
          final override = mark?['dayType'] == 'training'
              ? g['trainingCalories']
              : mark?['dayType'] == 'rest'
              ? g['restCalories']
              : null;
          return <String, dynamic>{
            ...base,
            'date': day,
            'complete': complete,
            'nutrients': {...base['nutrients'] ?? {}, 'caloriesKcal': kcal},
            'target':
                override ??
                (target == null
                    ? null
                    : jsonDecode(target.document)['caloriesKcal']) ??
                base['target'],
          };
        }(),
    ];
  }

  int? get streak {
    final assessed = {
      for (final d in daily)
        if (d['complete'] == true &&
            d['nutrients']['caloriesKcal'] != null &&
            (d['target'] ?? 0) > 0)
          d['date']:
              ((d['nutrients']['caloriesKcal'] / d['target']) - 1).abs() <=
              .10000001,
    };
    if (assessed.isEmpty) return null;
    int count = 0;
    var day = assessed.containsKey(dayKey(today)) ? today : shift(today, -1);
    while (assessed[dayKey(day)] == true) {
      count++;
      day = shift(day, -1);
    }
    return count;
  }

  Json get energy {
    final remote = cache['energy'] as Json?;
    if (remote?['confidence'] == 'moderate') return remote!;
    final g = latest('goal'),
        rmr = latest('composition', 'measuredRmr')?['measuredRmr'],
        base = rmr ?? g?['predictedBmr'],
        factor = g?['activityFactor'];
    if (base != null && factor != null) {
      return {
        'kcal': (base * factor).round(),
        'basis': rmr != null
            ? 'Measured RMR × selected activity factor'
            : 'Predicted BMR × selected activity factor',
        'confidence': 'initial',
        'completeDays': remote?['completeDays'] ?? 0,
      };
    }
    return remote ?? {};
  }

  List<Point> get points {
    final groups = <DateTime, List<double>>{};
    for (final w in weights) {
      (groups[calendar(w.measuredAt.toLocal())] ??= []).add(w.kilograms);
    }
    return groups.entries
        .map((e) => (day: e.key, kg: average(e.value)!))
        .toList()
      ..sort((a, b) => a.day.compareTo(b.day));
  }

  double? weightMean(int days, {int ago = 0}) {
    final end = shift(today, -ago), start = shift(end, 1 - days);
    return average(
      points
          .where((p) => !p.day.isBefore(start) && !p.day.isAfter(end))
          .map((p) => p.kg),
    );
  }

  List<Point> trend(int weeks, String style, {DateTime? ending}) {
    final end = ending ?? today;
    final start = shift(end, 1 - weeks * 7);
    final all = points.where((p) => !p.day.isAfter(end));
    if (style == 'Weigh-ins') {
      return weights
          .where(
            (w) =>
                !calendar(w.measuredAt.toLocal()).isBefore(start) &&
                !calendar(w.measuredAt.toLocal()).isAfter(end),
          )
          .map((w) => (day: w.measuredAt.toLocal(), kg: w.kilograms))
          .toList();
    }
    final output = <Point>[];
    if (style == 'Weekly average') {
      for (int i = 0; i < weeks; i++) {
        final a = shift(start, i * 7), b = shift(a, 7);
        final y = average(
          all
              .where((p) => !p.day.isBefore(a) && p.day.isBefore(b))
              .map((p) => p.kg),
        );
        if (y != null) output.add((day: shift(a, 3), kg: y));
      }
      return output;
    }
    final span = style == '14-day average' ? 14 : 7;
    for (final p in all.where((p) => !p.day.isBefore(start))) {
      final a = shift(p.day, 1 - span);
      output.add((
        day: p.day,
        kg: average(
          all
              .where((q) => !q.day.isBefore(a) && !q.day.isAfter(p.day))
              .map((q) => q.kg),
        )!,
      ));
    }
    return output;
  }

  List<double?> get weeklyAdherence {
    return List.generate(8, (i) {
      final end = shift(today, -7 * (7 - i)),
          start = dayKey(shift(end, -6)),
          last = dayKey(end);
      final known = daily.where(
        (d) =>
            d['date'].toString().compareTo(start) >= 0 &&
            d['date'].toString().compareTo(last) <= 0 &&
            d['complete'] == true &&
            d['nutrients']?['caloriesKcal'] != null &&
            (d['target'] ?? 0) > 0,
      );
      return known.isEmpty
          ? null
          : 100 *
                known
                    .where(
                      (d) =>
                          ((d['nutrients']['caloriesKcal'] / d['target']) - 1)
                              .abs() <=
                          .10000001,
                    )
                    .length /
                known.length;
    });
  }

  factory ProgressData.sample(DateTime now) {
    final ws = <LocalWeighIn>[], ds = <Json>[];
    for (int i = 0; i < 56; i++) {
      final d = shift(now, i - 55);
      if (i % 3 == 0 || i == 55) {
        ws.add(
          LocalWeighIn(
            id: 'sample-$i',
            measuredAt: d.add(const Duration(hours: 16)),
            kilograms: 86.8 - i * .061 + math.sin(i * .6) * .32,
            revision: 1,
          ),
        );
      }
      ds.add({
        'date': dayKey(d),
        'complete': true,
        'target': 2200,
        'nutrients': {'caloriesKcal': (i % 9 == 2 || i == 31) ? 2500 : 2150},
      });
    }
    ProgressRecord row(String k, Json v, {int ago = 0}) => ProgressRecord(
      id: '$k-$ago',
      kind: k,
      day: dayKey(shift(now, -ago)),
      revision: 1,
      document: jsonEncode(v),
    );
    return ProgressData(ws, [
      row('composition', {
        'method': 'DEXA',
        'weightKg': 83.3,
        'bodyFatPct': 22.4,
        'fatMassKg': 18.66,
        'fatFreeMassKg': 64.64,
      }),
      row('composition', {'method': 'DEXA', 'bodyFatPct': 24.1}, ago: 48),
      row('checkin', {'workoutsPlanned': 4, 'workoutsCompleted': 3}),
      row('cache', {
        'daily': ds,
        'week': {'streak': 7},
        'energy': {
          'kcal': 2440,
          'basis': '28-day recorded intake and smoothed weight change',
          'confidence': 'moderate',
          'completeDays': 28,
        },
      }),
    ], now);
  }
}
