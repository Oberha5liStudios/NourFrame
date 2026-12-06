import 'dart:async';
import 'package:healthos/src/wellness/sync.dart';
import 'package:healthos/src/health/controller.dart';

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:healthos/src/database/app_database.dart';
import 'package:healthos/src/providers.dart';
import 'package:healthos/src/progress/screen.dart';
import 'package:healthos/src/progress/model.dart';

void main() {
  test('offline weight edits, replay protection, and daily adherence survive a concurrent pull', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final now = DateTime.now(), day = dayKey(now);
    await db.progressWeight(now, 82, 'first');
    final w = (await db.select(db.localWeighIns).get()).single;
    await db.progressWeight(now, 80, 'corrected', existing: w);
    await expectLater(
      db.progressWeight(now, 83, 'stale', existing: w),
      throwsStateError,
    );
    await db.saveTargets({'caloriesKcal': 2200}, 0);
    await db.saveProgress('set_diary_completeness', day, {'complete': true});
    await db.mergeProgress({
      'date': day,
      'entries': [],
      'weights': [],
      'daily': [],
      'week': {},
      'month': {},
      'history': [],
      'energy': {},
    });
    final ws = await db.select(db.localWeighIns).get(),
        rs = await db.select(db.progressRecords).get(),
        queue = await db.select(db.syncOutbox).get();
    final d = ProgressData(ws, rs, calendar(now), queue: queue);
    expect(ws.single.kilograms, 80);
    expect(d.weightMean(7), 80);
    expect(d.daily.single['nutrients']['caloriesKcal'], 0);
    expect(d.weeklyAdherence.last, 0);
    expect(jsonDecode(queue.first.payloadJson)['input']['revision'], 0);
  });
  testWidgets(
    'Progress shows the empty chart and then the user’s measured weight',
    (t) async {
      final weights = StreamController<List<LocalWeighIn>>();
      addTearDown(weights.close);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.now();
      final stamp = DateTime(now.year, now.month, now.day - 1, 12).millisecondsSinceEpoch;
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            healthSettingsProvider.overrideWith((_) => Stream.value({
              'config': {'categories': ['weight', 'bodyFat']},
            })),
            wellnessRowsProvider.overrideWith((_)=>Stream.value([])),
            healthRowsProvider.overrideWith((_) => Stream.value([
              HealthSample(metric: 'bodyFat', source: 'fixture', externalId: 'sample',
                startMs: stamp, endMs: stamp, amount: 21, label: ''),
            ])),
            progressFoodsProvider.overrideWith((_) => Stream.value([])),
            progressQueueProvider.overrideWith((_) => Stream.value([])),
            progressRecordsProvider.overrideWith((ref) => Stream.value([])),
            progressWeightsProvider.overrideWith((ref) => weights.stream),
          ],
          child: MaterialApp(
            home: Scaffold(body: ProgressScreen(onProfile: (_) {})),
          ),
        ),
      );
      weights.add([]);
      await t.pump();
      await t.pump();
      expect(find.text('Body measurements'), findsNothing);
      expect(find.text('Current Weight'), findsOneWidget);
      expect(find.text('Body Fat'), findsOneWidget);
      expect(find.textContaining('21.0'), findsWidgets);
      expect(find.text('View sample'), findsNothing);
      expect(find.text('Log a weigh-in'), findsOneWidget);
      weights.add([LocalWeighIn(id: 'fixture', measuredAt: DateTime.now(), kilograms: 80,
        revision: 1, note: null)]);
      await t.pump();
      await t.pump();
      expect(find.textContaining('176.4'), findsWidgets);
      expect(find.text('Log a weigh-in'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
    },
  );
}
