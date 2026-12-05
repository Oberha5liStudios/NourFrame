import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../health/data.dart';
import '../nutrition/food.dart';

const goalsId = 'c6000000-0000-4000-8000-000000000001';
const defaults = <String, dynamic>{
  'steps': 8000,
  'walkMinutes': 40,
  'waterMl': null,
};
String doseId(String schedule, String day, int minute) => const Uuid().v5(
  Namespace.url.value,
  'nourframe/dose/$schedule/$day/$minute',
);
String clockTime(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
String elapsed(int ms) {
  final s = ms ~/ 1000;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

String pace(double meters, int ms) => meters >= 10 && ms > 0
    ? '${elapsed((ms * 1000 / meters).round())} /km'
    : '—';
String distance(num meters) => meters < 1000
    ? '${meters.round()} m'
    : '${(meters / 1000).toStringAsFixed(2)} km';

class DailyDose {
  DailyDose(this.schedule, this.minute, this.log);
  final WellnessEntry schedule;
  final int minute;
  final WellnessEntry? log;
}

class WellnessHistory {
  WellnessHistory(List<WellnessEntry> all)
    : rows = all.where((r) => r.document != null).toList();
  final List<WellnessEntry> rows;
  Json get goals =>
      rows.where((r) => r.id == goalsId).firstOrNull?.data ?? defaults;
  List<WellnessEntry> kind(String k) => rows.where((r) => r.kind == k).toList();
  List<WellnessEntry> get walks =>
      kind('walk')..sort((a, b) => b.data['start'].compareTo(a.data['start']));
  List<WellnessEntry> water(String day) =>
      kind('water').where((r) => r.day == day).toList()
        ..sort((a, b) => b.data['at'].compareTo(a.data['at']));
  int waterTotal(String day) =>
      water(day).fold<int>(0, (sum, r) => sum + (r.data['ml'] as int));
  List<DailyDose> doses(String day) {
    final logs = {
      for (final r in kind('dose').where((r) => r.day == day)) r.id: r,
    };
    final doses = <DailyDose>[];
    for (final schedule in kind('schedule')) {
      final value = schedule.data, end = value['through'] as String?;
      if (day.compareTo(schedule.day) < 0 ||
          end != null && day.compareTo(end) > 0) {
        continue;
      }
      for (final t in (value['times'] as List).cast<int>()) {
        doses.add(DailyDose(schedule, t, logs[doseId(schedule.id, day, t)]));
      }
    }
    return doses..sort((a, b) => a.minute.compareTo(b.minute));
  }

  Iterable<TrainingSession> get gps => walks.map((r) {
    final v = r.data;
    return TrainingSession(
      'GPS walk',
      DateTime.parse(v['start']).millisecondsSinceEpoch,
      DateTime.parse(v['end']).millisecondsSinceEpoch,
      'NourFrame GPS',
      activeMs: v['activeMs'],
    );
  });
}

class WalkPeriod {
  WalkPeriod(WellnessHistory history, DateTime end, int days) {
    final first = dateKey(DateTime(end.year, end.month, end.day - days + 1)),
        last = dateKey(end);
    for (final r in history.walks.where(
      (r) => r.day.compareTo(first) >= 0 && r.day.compareTo(last) <= 0,
    )) {
      final v = jsonDecode(r.document!) as Json;
      count++;
      meters += (v['meters'] as num).toDouble();
      activeMs += v['activeMs'] as int;
    }
  }
  int count = 0, activeMs = 0;
  double meters = 0;
}
