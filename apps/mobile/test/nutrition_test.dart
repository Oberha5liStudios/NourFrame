import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:healthos/src/providers.dart';
import 'package:healthos/src/database/app_database.dart';
import 'package:healthos/src/nutrition/food.dart';
import 'package:healthos/src/nutrition/screen.dart';
import 'package:healthos/src/services/api_service.dart';

Json food() => {
  'kind': 'food',
  'name': 'Test ingredient',
  'portion': '100 g',
  'gramsPerServing': 100,
  'verifiedAt': '2026-01-01T00:00:00Z',
  'nutrients': {
    'caloriesKcal': 240,
    'proteinGrams': 8,
    'fiberGrams': null,
    'carbohydrateGrams': null,
    'fatGrams': 0,
  },
};
void main() {
  test('version one phone diary survives the Phase 2 upgrade', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (sqlite) {
          sqlite.execute(
            'CREATE TABLE local_food_logs (id TEXT PRIMARY KEY, planned_meal_id TEXT, consumed_at INTEGER NOT NULL, name_snapshot TEXT NOT NULL, portion_snapshot TEXT NOT NULL, nutrients_snapshot_json TEXT NOT NULL, servings REAL NOT NULL, note TEXT)',
          );
          sqlite.execute(
            "INSERT INTO local_food_logs VALUES ('old',NULL,1,'Previous entry','1 serving','{}',1,NULL)",
          );
          sqlite.execute('CREATE TABLE local_weigh_ins (id TEXT PRIMARY KEY, measured_at INTEGER NOT NULL, kilograms REAL NOT NULL, note TEXT)');
          sqlite.execute('CREATE TABLE local_planned_meals (id TEXT PRIMARY KEY)');
          sqlite.execute('PRAGMA user_version=1');
        },
      ),
    );
    addTearDown(db.close);
    final previous = await db.select(db.localFoodLogs).getSingle();
    expect(previous.nameSnapshot, 'Previous entry');
    expect(previous.sourceJson, isNull);
    expect(await db.select(db.libraryItems).get(), isEmpty);
    expect(await db.select(db.dailyTargets).get(), isEmpty);
  });
  test(
    'offline portions, version conflicts and immutable recipe diary',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final f = food(), date = DateTime(2026, 3, 8, 12);
      final recipe = composite({
        ...f,
        'kind': 'recipe',
        'yieldServings': 2,
        'ingredients': [
          {
            'food': f,
            'quantity': {'amount': 50, 'unit': 'g'},
          },
        ],
      });
      expect(recipe['nutrients']['caloriesKcal'], 60);
      await db.saveFood('fixture', recipe, 0);
      await db.logFood(recipe, .5, 'serving', date);
      await db.saveFood('fixture', {...recipe, 'name': 'Edited'}, 1);
      await expectLater(db.saveFood('fixture', recipe, 1), throwsStateError);
      final row = (await db.diary(date).first).single;
      expect(row.nameSnapshot, 'Test ingredient');
      expect(jsonDecode(row.nutrientsSnapshotJson)['caloriesKcal'], 30);
      expect(jsonDecode(row.nutrientsSnapshotJson)['fiberGrams'], isNull);
      expect(await db.diary(date.add(const Duration(days: 1))).first, isEmpty);
      final queue = await db.select(db.syncOutbox).get();
      expect(queue.length, 3);
      expect(
        jsonDecode(
          queue.singleWhere((q) => q.operation == 'diary').payloadJson,
        )['id'],
        row.id,
      );
      final conflict = NutritionConflict('library', 'fixture', {
        'id': 'fixture',
        'revision': 4,
        'food': {...recipe, 'name': 'Server'},
      });
      await conflict.resolve(db, keepLocal: true);
      expect((await db.select(db.libraryItems).getSingle()).revision, 5);
      expect(
        (await db.select(db.syncOutbox).get()).map((q) => q.operation),
        containsAll(['diary', 'library']),
      );
      expect(() => portions(f, 1, 'cup'), throwsFormatException);
    },
  );
  testWidgets('the approved daily targets sync to all five Nutrition indicators', (tester) async {
    final day = DateTime(2026, 5, 4);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final target = await tester.runAsync(() async {
      final response = jsonDecode(await File('test/fixtures/approved-targets.json').readAsString()) as Json;
      await db.mergeDailyTargets(response);
      await db.mergeDailyTargets({'revision': 0, 'targets': null});
      return db.select(db.dailyTargets).getSingle();
    });
    expect(target!.revision, 1);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        targetsProvider.overrideWith((_) => Stream.value(target)),
        diaryProvider(day).overrideWith((_) => Stream.value([])),
      ],
      child: MaterialApp(home: Scaffold(body: DaySummary(day: day))),
    ));
    await tester.pumpAndSettle();
    expect(find.text('/ 2110 kcal'), findsOneWidget);
    for (final grams in [135, 240, 65, 29]) {
      expect(find.textContaining(' / $grams g'), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('opens the interactive food library from Nutrition', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryProvider.overrideWith((_) => Stream.value([])),
          targetsProvider.overrideWith((_) => Stream.value(null)),
          pendingProvider.overrideWith((_) => Stream.value(0)),
          recentProvider.overrideWith((_) => Stream.value([])),
          diaryProvider(DateUtils.dateOnly(DateTime.now()))
              .overrideWith((_) => Stream.value([])),
        ],
        child: const MaterialApp(home: Scaffold(body: NutritionScreen())),
      ),
    );
    await tester.pump();
    final button = find.text('Log food');
    await tester.scrollUntilVisible(
      button,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Food library'), findsOneWidget);
    await tester.tap(find.text('Quick entry'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Name'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
