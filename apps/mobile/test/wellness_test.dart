import 'dart:convert';

import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:healthos/src/app.dart';
import 'package:healthos/src/database/app_database.dart';
import 'package:healthos/src/health/data.dart';
import 'package:healthos/src/wellness/model.dart';
import 'package:healthos/src/wellness/walk.dart';

void main() {
  testWidgets('Tamble stays light when the phone changes appearance', (
    tester,
  ) async {
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWith((_) async => null)],
        child: const HealthOsApp(),
      ),
    );
    for (final mode in [Brightness.dark, Brightness.light, Brightness.dark]) {
      dispatcher.platformBrightnessTestValue = mode;
      await tester.pumpAndSettle();
      final context = tester.element(find.bySemanticsLabel('Tamble'));
      expect(Theme.of(context).brightness, Brightness.light);
      expect(
        context.findAncestorWidgetOfExactType<Material>()!.color,
        Colors.white,
      );
    }
  });
  test('routine history keeps daily dose status, water corrections and pending edits offline', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    const day = '2026-01-10', next = '2026-01-11';
    await db.saveWellness('schedule', 's', day, {
      'name': 'Fixture',
      'unit': 'unit',
      'dose': 1,
      'times': [670, 800],
      'through': next,
      'reminders': false,
    });
    final log = doseId('s', day, 670);
    await db.saveWellness('dose', log, day, {'status': 'taken'});
    await db.saveWellness('dose', log, day, {'status': 'skipped'}, expected: 1);
    await db.saveWellness('water', 'w', day, {
      'ml': 250,
      'at': '${day}T08:00:00Z',
    });
    await db.saveWellness('water', 'w2', next, {
      'ml': 500,
      'at': '${next}T08:00:00Z',
    });
    await db.mergeWellness([
      {
        'id': 'w',
        'kind': 'water',
        'day': day,
        'revision': 3,
        'value': {'ml': 10},
      },
    ], 12);
    Future<WellnessHistory> history() async =>
        WellnessHistory(await db.select(db.wellnessEntries).get());
    final h = await history();
    expect(h.waterTotal(day), 250);
    expect(h.waterTotal(next), 500);
    expect(h.doses(day).first.log!.data['status'], 'skipped');
    expect(h.doses(next).first.log, isNull);
    expect(h.doses('2026-01-12'), isEmpty);
    await db.saveWellness('water', 'w', day, null, expected: 1);
    expect((await history()).waterTotal(day), 0);
    await expectLater(
      db.saveWellness('water', 'w', day, {}, expected: 1),
      throwsStateError,
    );
    final remote = {
      'id': 'w2',
      'kind': 'water',
      'revision': 2,
      'day': next,
      'value': null,
    };
    await (db.update(db.wellnessEntries)..where((r) => r.id.equals('w2')))
        .write(WellnessEntriesCompanion(conflict: Value(jsonEncode(remote))));
    await db.resolveWellness((await db.wellnessEntry('w2'))!, true);
    final kept = (await db.wellnessEntry('w2'))!;
    expect(kept.revision, 3);
    expect(kept.conflict, isNull);
    expect(kept.data['ml'], 500);
    final writes = (await db.wellnessQueue())
        .map((q) => jsonDecode(q.payloadJson))
        .where((q) => q['id'] == 'w2');
    expect(writes.single['revision'], 2);
    expect(await db.select(db.localFoodLogs).get(), isEmpty);
    expect(await db.select(db.localPlannedMeals).get(), isEmpty);
  });
  test('interrupted walks recover paused, keep precise fixes local, and exclude pause time', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final from = DateTime.now().subtract(const Duration(minutes: 3));
    final t = from.millisecondsSinceEpoch;
    await db.putHealthSetting('activeWalk', {
      'id': 'w',
      'start': t,
      'bank': 2000,
      'since': t + 1000,
      'checkpoint': t + 4000,
      'status': 'recording',
      'meters': 12.0,
      'leg': 1,
    });
    await db
        .into(db.walkFixes)
        .insert(
          WalkFix(
            walkId: 'w',
            stamp: t + 1000,
            leg: 1,
            latitude: 1,
            longitude: 2,
          ),
        );
    final recorder = WalkRecorder(db);
    addTearDown(recorder.dispose);
    await recorder.ready;
    expect(recorder.running, false);
    expect(recorder.activeMs, 5000);
    expect(recorder.points, hasLength(1));
    await recorder.finish(70);
    final row = (await db.wellnessEntry('w'))!;
    expect(row.data['activeMs'], 5000);
    expect(row.data['kcal'], closeTo(.42, .001));
    expect(row.data['shareSummary'], false);
    expect(row.data.containsKey('route'), false);
    final h = WellnessHistory([row]);
    final period = WalkPeriod(h, DateTime.now(), 7);
    expect(period.meters, 12);
    expect(period.activeMs, 5000);
    final wearable = HealthSample(
      metric: 'workouts',
      source: 'Watch',
      externalId: 'fixture',
      startMs: t,
      endMs: DateTime.parse(row.data['end']).millisecondsSinceEpoch,
      amount: 0,
      label: 'Walking',
    );
    expect(sessions([wearable], {}, gps: h.gps).single.source, 'Tamble GPS');
    final cycling = wearable.copyWith(label: 'Cycling');
    expect(sessions([cycling], {}, gps: h.gps), hasLength(2));
    final privatePayload = (await db.wellnessQueue()).single.payloadJson;
    expect(jsonDecode(privatePayload)['value'].containsKey('route'), false);
    await db.saveWellness('walk', 'w', row.day, {
      ...row.data,
      'shareSummary': true,
      'route': [
        [1, 2, 1],
      ],
    });
    final original = jsonDecode(
      (await db.wellnessQueue()).last.payloadJson,
    )['mutationId'];
    await db.saveWellness('walk', 'w', row.day, row.data);
    final writes = (await db.wellnessQueue())
        .map((q) => jsonDecode(q.payloadJson))
        .toList();
    expect(writes[1]['supersedes'], original);
    expect(writes[1]['mutationId'], isNot(original));
    for (final q in writes) {
      expect(q['value'].containsKey('route'), false);
      expect(q['value']['shareSummary'], false);
    }
    expect(await db.routeFixes('w'), hasLength(1));
    await db.saveWellness('walk', 'w', row.day, null);
    expect(await db.routeFixes('w'), isEmpty);
  });
}
