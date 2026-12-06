part of 'app_database.dart';

String plannerDate(DateTime day) =>
    day.toLocal().toIso8601String().split('T').first;
DateTime plannerMonday(DateTime day) =>
    DateTime(day.year, day.month, day.day - day.weekday + 1);
String plannerId() => const Uuid().v4();
const pantryKey = '323abad4-134a-40b9-83b0-23f556be9bbc';

LocalPlannedMeal plannedRow(Json data, bool published) => LocalPlannedMeal(
  id: data['id'],
  mealPlanId: data['mealPlanId'],
  scheduledAt: DateTime.parse(data['scheduledAt']).toUtc(),
  timeZone: data['timeZone'],
  category: data['category'],
  name: data['name'],
  portionDescription: data['portionDescription'],
  nutrientsJson: jsonEncode(data['nutrients']),
  detailsJson: jsonEncode(data['details'] ?? {}),
  published: published,
  status: data['status'] ?? 'planned',
  revision: data['revision'] ?? 1,
);
Json plannedInput(LocalPlannedMeal meal) => {
  'id': meal.id,
  'scheduledAt': meal.scheduledAt.toUtc().toIso8601String(),
  'timeZone': meal.timeZone,
  'category': meal.category,
  'name': meal.name,
  'portionDescription': meal.portionDescription,
  'nutrients': jsonDecode(meal.nutrientsJson),
  'details': jsonDecode(meal.detailsJson),
};

extension PlannerStore on AppDatabase {
  Stream<List<LocalPlannedMeal>> plannerWeek(DateTime monday) =>
      (select(localPlannedMeals)
            ..where(
              (e) =>
                  e.scheduledAt.isBiggerOrEqualValue(monday.toUtc()) &
                  e.scheduledAt.isSmallerThanValue(
                    DateTime(monday.year, monday.month, monday.day + 7).toUtc(),
                  ),
            )
            ..orderBy([(r) => OrderingTerm.asc(r.scheduledAt)]))
          .watch();
  Future<Json?> planDoc(String id) async {
    final row = await (select(
      plannerDocuments,
    )..where((r) => r.id.equals(id))).getSingleOrNull();
    return row == null ? null : jsonDecode(row.document) as Json;
  }

  Future<void> putDoc(String id, String kind, String week, Json data) =>
      into(plannerDocuments).insertOnConflictUpdate(
        PlannerDocument(
          id: id,
          kind: kind,
          week: week,
          document: jsonEncode(data),
        ),
      );
  Future<void> plannerQueue(String action, Json payload) {
    final key = plannerId();
    return _queue('planner', key, {
      'action': action,
      'input': {'mutationId': key, ...payload},
    });
  }

  Future<void> addMeal(
    String week,
    String zone,
    Json input, {
    String? planId,
    bool publish = true,
    String title = 'Weekly meal plan',
  }) => transaction(() async {
    final pid = planId ?? plannerId(), id = input['id'] ?? plannerId();
    final meal = {...input, 'id': id};
    final plan = await planDoc(pid);
    if (plan == null) {
      final body = {
        'id': pid,
        'weekStartsOn': week,
        'timeZone': zone,
        'title': title,
        'meals': [meal],
        'publish': publish,
        'idempotencyKey': plannerId(),
      };
      await _queue('createPlan', body['idempotencyKey'] as String, body);
    } else {
      await plannerQueue('add_planned_meal', {
        'id': pid,
        'revision': plan['revision'],
        'meal': meal,
      });
    }
    final pub = plan == null ? publish : plan['status'] == 'published';
    await putDoc(pid, 'plan', week, {
      'id': pid,
      'title': plan?['title'] ?? title,
      'weekStartsOn': week,
      'timeZone': zone,
      'status': pub ? 'published' : 'draft',
      'revision': (plan?['revision'] ?? 0) + 1,
    });
    await into(localPlannedMeals)
        .insert(plannedRow({...meal, 'mealPlanId': pid}, pub));
  });
  Future<void> publishPlan(String id) => transaction(() async {
    final p = (await planDoc(id))!;
    await plannerQueue('publish_meal_plan', {
      'id': id,
      'revision': p['revision'],
    });
    await putDoc(id, 'plan', p['weekStartsOn'], {
      ...p,
      'status': 'published',
      'revision': p['revision'] + 1,
    });
    await (update(localPlannedMeals)..where((m) => m.mealPlanId.equals(id)))
        .write(const LocalPlannedMealsCompanion(published: Value(true)));
  });
  Future<void> undoConsumption(LocalPlannedMeal meal) => transaction(() async {
    final n =
        await (update(localPlannedMeals)..where(
              (m) =>
                  m.id.equals(meal.id) &
                  m.status.equals('consumed') &
                  m.revision.equals(meal.revision),
            ))
            .write(
              LocalPlannedMealsCompanion(
                status: const Value('planned'),
                revision: Value(meal.revision + 1),
              ),
            );
    if (n != 1) throw StateError('Meal changed. Reopen it.');
    await (delete(
      localFoodLogs,
    )..where((r) => r.plannedMealId.equals(meal.id))).go();
    await plannerQueue('undo_planned_consumption', {
      'id': meal.id,
      'revision': meal.revision,
    });
  });
  Future<void> editMeal(
    LocalPlannedMeal meal,
    String action, [
    Json? replacement,
  ]) => transaction(() async {
    final current = await (select(
      localPlannedMeals,
    )..where((m) => m.id.equals(meal.id))).getSingleOrNull();
    if (current?.revision != meal.revision || current?.status != 'planned') {
      throw StateError('Meal changed. Reopen it.');
    }
    if (plannerDate(meal.scheduledAt).compareTo(plannerDate(DateTime.now())) <
        0) {
      throw StateError('Past meals are read-only.');
    }
    final p = (await planDoc(meal.mealPlanId))!;
    await plannerQueue(action, {
      'id': meal.id,
      'revision': meal.revision,
      'meal': ?replacement,
    });
    if (action == 'remove_planned_meal') {
      await (delete(
        localPlannedMeals,
      )..where((r) => r.id.equals(meal.id))).go();
    } else {
      await into(localPlannedMeals).insertOnConflictUpdate(
        plannedRow({
          ...plannedInput(meal),
          ...?replacement,
          'id': meal.id,
          'mealPlanId': meal.mealPlanId,
          'revision': meal.revision + 1,
          'status': action == 'skip_planned_meal' ? 'skipped' : 'planned',
        }, meal.published),
      );
    }
    await putDoc(p['id'], 'plan', p['weekStartsOn'], {
      ...p,
      'revision': p['revision'] + 1,
    });
  });
  Future<String> createList(String week, String title, List<Json> items) =>
      transaction(() async {
        final id = plannerId(),
            doc = {'weekStartsOn': week, 'title': title, 'items': items};
        await plannerQueue('create_grocery_list', {'id': id, 'list': doc});
        await putDoc(id, 'list', week, {'id': id, 'revision': 1, ...doc});
        return id;
      });
  Future<void> groceryItem(String listId, String action, Json item) =>
      transaction(() async {
        final doc = (await planDoc(listId))!,
            items = (doc['items'] as List).cast<Json>().toList();
        final index = items.indexWhere((i) => i['id'] == item['id']);
        if (action == 'add_grocery_item') {
          items.add(item);
        } else if (index < 0) {
          throw StateError('Item was removed.');
        } else if (action == 'remove_grocery_item') {
          items.removeAt(index);
        } else {
          items[index] = {...items[index], ...item};
        }
        await plannerQueue(action, {
          'id': listId,
          'revision': doc['revision'],
          if (action == 'mark_grocery_item_purchased') ...{
            'itemId': item['id'],
            'purchased': item['purchased'],
          } else if (action == 'remove_grocery_item')
            'itemId': item['id']
          else
            'item': item,
        });
        await putDoc(listId, 'list', doc['weekStartsOn'], {
          ...doc,
          'revision': doc['revision'] + 1,
          'items': items,
        });
      });
  Future<void> savePantry(List<Json> items, {required int revision}) =>
      transaction(() async {
        final doc = await planDoc(pantryKey);
        if ((doc?['revision'] ?? 0) != revision) {
          throw StateError('Pantry changed. Reopen it.');
        }
        await plannerQueue('update_pantry_inventory', {
          'id': pantryKey,
          'items': items,
          'revision': revision,
        });
        await putDoc(pantryKey, 'pantry', '', {
          'revision': revision + 1,
          'items': items,
        });
      });
  Future<void> cacheWeek(String week, Json data) => transaction(() async {
    final pending =
        await (select(syncOutbox)
              ..where(
                (r) => r.operation.isIn([
                  'planner',
                  'createPlan',
                  'consumePlannedMeal',
                  'correctDiary',
                ]),
              )
              ..limit(1))
            .getSingleOrNull();
    if (pending != null) return;
    final old = await (select(
      plannerDocuments,
    )..where((r) => r.week.equals(week) & r.kind.equals('plan'))).get();
    final plans = (data['plans'] as List).cast<Json>();
    final ids = {
      for (final p in plans) p['id'] as String: p['status'] == 'published',
    };
    final previous = {...old.map((p) => p.id), ...ids.keys};
    await (delete(
      localPlannedMeals,
    )..where((r) => r.mealPlanId.isIn(previous))).go();
    await (delete(
      plannerDocuments,
    )..where((r) => r.week.equals(week) & r.kind.isIn(['plan', 'list']))).go();
    for (final p in plans) {
      await putDoc(p['id'], 'plan', week, p);
    }
    for (final m in (data['meals'] as List).cast<Json>()) {
      await into(localPlannedMeals)
          .insertOnConflictUpdate(plannedRow(m, ids[m['mealPlanId']] ?? false));
    }
    for (final l in (data['lists'] as List).cast<Json>()) {
      await putDoc(l['id'], 'list', week, {
        'id': l['id'],
        'revision': l['revision'],
        ...l['document'] as Json,
      });
    }
    await putDoc(pantryKey, 'pantry', '', data['pantry'] as Json);
  });
}
