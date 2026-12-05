import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthos/src/database/app_database.dart';
import 'package:healthos/src/planner/screen.dart' show shoppingNeeds;
import 'package:healthos/src/services/notification_service.dart';

void main() {
  test(
    'draft, publication, shopping and consumed snapshots work offline',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.now(),
          week = plannerDate(plannerMonday(now)),
          plan = plannerId();
      final meal = {
        'id': plannerId(),
        'timeZone': 'UTC',
        'scheduledAt': now.toUtc().toIso8601String(),
        'category': 'lunch',
        'name': 'Test bowl',
        'portionDescription': '1 bowl',
        'nutrients': {
          'caloriesKcal': 400,
          'proteinGrams': 20,
          'carbohydrateGrams': 40,
          'fatGrams': 12,
          'fiberGrams': null,
        },
        'details': {
          'household': 3,
          'ingredients': [
            {'name': 'Beans', 'unit': 'g', 'amount': 100},
            {'name': 'Beans', 'unit': 'kg', 'amount': .1},
          ],
        },
      };
      await db.addMeal(week, 'UTC', meal, planId: plan, publish: false);
      expect(await db.watchMealsForDay(now).first, isEmpty);
      final draft = await db.select(db.localPlannedMeals).getSingle();
      await db.consumeMeal(draft);
      expect(await db.select(db.localFoodLogs).get(), isEmpty);
      await db.publishPlan(plan);
      final row = (await db.watchMealsForDay(now).first).single;
      expect(
        await db.diary(now).first,
        isEmpty,
        reason: 'Publishing a meal plan must leave actual intake unchanged.',
      );
      final stock = [
        {
          'id': 'beans',
          'name': 'Beans',
          'unit': 'g',
          'amount': 125,
          'uncertain': true,
        },
      ];
      expect(shoppingNeeds([row], stock, {}, false, []).single['amount'], 600);
      final needs = shoppingNeeds([row], stock, {'beans'}, false, []);
      expect(needs.single['amount'], 475);
      final list = await db.createList(week, 'Groceries', needs);
      await db.groceryItem(list, 'mark_grocery_item_purchased', {
        'id': needs.single['id'],
        'purchased': true,
      });
      expect((await db.planDoc(list))!['items'][0]['purchased'], true);
      await Future.wait([db.consumeMeal(row), db.consumeMeal(row)]);
      final log = await db.select(db.localFoodLogs).getSingle();
      expect(jsonDecode(log.nutrientsSnapshotJson)['caloriesKcal'], 400);
      expect(jsonDecode(log.nutrientsSnapshotJson)['fiberGrams'], null);
      await db.cacheWeek(week, {
        'plans': [],
        'meals': [],
        'lists': [],
        'pantry': {'revision': 0, 'items': []},
      });
      expect(
        (await db.select(db.localPlannedMeals).getSingle()).status,
        'consumed',
      );
      expect(NotificationService.stableId('abc'), 440920331);
    },
  );
}
