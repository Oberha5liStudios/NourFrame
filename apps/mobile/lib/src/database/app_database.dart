import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../nutrition/food.dart';

part 'app_database.g.dart';
part 'planner_store.dart';
part 'progress_store.dart';
part 'health_store.dart';
part 'account_store.dart';
part 'wellness_store.dart';

class LocalPlannedMeals extends Table {
  TextColumn get id => text()();
  TextColumn get mealPlanId => text()();
  DateTimeColumn get scheduledAt => dateTime()();
  TextColumn get timeZone => text()();
  TextColumn get category => text()();
  TextColumn get name => text().withLength(min: 1, max: 180)();
  TextColumn get portionDescription => text()();
  TextColumn get nutrientsJson => text()();
  TextColumn get detailsJson => text().withDefault(const Constant('{}'))();
  BoolColumn get published => boolean().withDefault(const Constant(true))();
  TextColumn get status => text().withDefault(const Constant('planned'))();
  IntColumn get revision => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class PlannerDocuments extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get week => text()();
  TextColumn get document => text()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalFoodLogs extends Table {
  TextColumn get sourceJson => text().nullable()();
  TextColumn get id => text()();
  TextColumn get plannedMealId => text().nullable()();
  DateTimeColumn get consumedAt => dateTime()();
  TextColumn get nameSnapshot => text()();
  TextColumn get portionSnapshot => text()();
  TextColumn get nutrientsSnapshotJson => text()();
  RealColumn get servings => real()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SyncOutbox extends Table {
  TextColumn get id => text()();
  TextColumn get operation => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  IntColumn get attempts => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalWeighIns extends Table {
  IntColumn get revision => integer().withDefault(const Constant(1))();
  TextColumn get id => text()();
  DateTimeColumn get measuredAt => dateTime()();
  RealColumn get kilograms => real()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LibraryItems extends Table {
  TextColumn get id => text()();
  IntColumn get revision => integer()();
  TextColumn get document => text()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ProgressRecords extends Table {
 TextColumn get id=>text()();
 TextColumn get kind=>text()();
 TextColumn get day=>text()();
 IntColumn get revision=>integer()();
 TextColumn get document=>text()();
 @override Set<Column<Object>> get primaryKey=>{id};
}
class ProgressFiles extends Table {
 TextColumn get id=>text()();
 BlobColumn get bytes=>blob()();
 @override Set<Column<Object>> get primaryKey=>{id};
}
class DailyTargets extends Table {
  IntColumn get id => integer()();
  IntColumn get revision => integer()();
  TextColumn get document => text()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    LocalPlannedMeals,
    PlannerDocuments,
    LocalFoodLogs,
    SyncOutbox,
    LocalWeighIns,
    LibraryItems,
    DailyTargets,
    ProgressRecords,
    ProgressFiles,
    HealthSamples,
    HealthSettings,
    WellnessEntries,
    WalkFixes,
  ],
)
class AppDatabase extends _$AppDatabase {
  final String filename;
  AppDatabase([QueryExecutor? executor, this.filename = 'healthos.sqlite'])
    : super(executor ?? _openConnection(filename));

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if(from<6){await m.createTable(wellnessEntries);await m.createTable(walkFixes);}
      if(from<5){await m.createTable(healthSamples);await m.createTable(healthSettings);}
      if(from<4){
        await m.createTable(progressRecords);
        await m.createTable(progressFiles);
        await m.addColumn(localWeighIns,localWeighIns.revision);
      }
      if (from < 3) {
        await m.createTable(plannerDocuments);
        await m.addColumn(localPlannedMeals,localPlannedMeals.detailsJson);
        await m.addColumn(localPlannedMeals,localPlannedMeals.published);
      }
      if (from < 2) {
        await m.createTable(libraryItems);
        await m.createTable(dailyTargets);
        await m.addColumn(localFoodLogs, localFoodLogs.sourceJson);
      }
    },
  );

  Stream<List<LocalFoodLog>> diary(DateTime day) =>
      (select(localFoodLogs)
            ..where(
              (e) =>
                  e.consumedAt.isBiggerOrEqualValue(
                    DateTime(day.year, day.month, day.day).toUtc(),
                  ) &
                  e.consumedAt.isSmallerThanValue(
                    DateTime(day.year, day.month, day.day + 1).toUtc(),
                  ),
            )
            ..orderBy([(e) => OrderingTerm.desc(e.consumedAt)]))
          .watch();

  Future<void> _queue(String operation, String id, Json payload) =>
      into(syncOutbox).insert(
        SyncOutboxCompanion.insert(
          id: id,
          operation: operation,
          payloadJson: jsonEncode(payload),
        ),
      );

  Future<void> saveFood(String id, Json input, int revision) => transaction(
    () async {
      final existing = await (select(
        libraryItems,
      )..where((e) => e.id.equals(id))).getSingleOrNull();
      if ((existing?.revision ?? 0) != revision) {
        throw StateError('Food changed. Reopen the editor.');
      }
      final food = composite(input);
      final key = const Uuid().v4();
      await into(libraryItems).insertOnConflictUpdate(
        LibraryItem(id: id, revision: revision + 1, document: jsonEncode(food)),
      );
      await _queue('library', key, {
        'id': id,
        'revision': revision,
        'mutationId': key,
        'food': food,
      });
    },
  );

  Future<void> mergeDailyTargets(Json day) async {
    final target = await select(dailyTargets).getSingleOrNull();
    final pending = await (select(syncOutbox)
          ..where((item) => item.operation.equals('targets'))
          ..limit(1))
        .getSingleOrNull();
    if (pending == null && day['targets'] != null && (target?.revision ?? 0) < day['revision']) {
      await into(dailyTargets).insertOnConflictUpdate(DailyTarget(
        id: 1, revision: day['revision'], document: jsonEncode(day['targets']),
      ));
    }
  }

  Future<void> saveTargets(Json targets, int revision) => transaction(() async {
    final current = await select(dailyTargets).getSingleOrNull();
    if ((current?.revision ?? 0) != revision) {
      throw StateError('Targets changed. Reopen the editor.');
    }
    final key = const Uuid().v4();
    await into(dailyTargets).insertOnConflictUpdate(
      DailyTarget(id: 1, revision: revision + 1, document: jsonEncode(targets)),
    );
    await putProgress('target-$key','localTarget',plannerDate(DateTime.now()),revision+1,targets);
    await _queue('targets', key, {
      'revision': revision,
      'mutationId': key,
      'targets': targets,
    });
  });

  Future<void> logFood(Json food, double amount, String unit, DateTime when) =>
      transaction(() async {
        final id = const Uuid().v4();
        final source = snapshot(food);
        final servings = portions(food, amount, unit);
        await into(localFoodLogs).insert(
          LocalFoodLogsCompanion.insert(
            id: id,
            consumedAt: when.toUtc(),
            nameSnapshot: food['name'],
            portionSnapshot: food['portion'],
            servings: servings,
            sourceJson: Value(jsonEncode(source)),
            nutrientsSnapshotJson: jsonEncode(
              scale(food['nutrients'], servings),
            ),
          ),
        );
        await _queue('diary', id, {
          'id': id,
          'consumedAt': when.toUtc().toIso8601String(),
          'food': source,
          'quantity': {'amount': amount, 'unit': unit},
        });
      });

  SimpleSelectStatement<$PlannerDocumentsTable, PlannerDocument> diaryConflicts(String day) =>
    select(plannerDocuments)..where((r) => r.kind.equals('diaryConflict') & r.week.equals(day));
  Future<int> dismissDiaryConflicts(String day) =>
    (delete(plannerDocuments)..where((r) => r.kind.equals('diaryConflict') & r.week.equals(day))).go();

  Future<void> correctDiary(LocalFoodLog original, Json? replacement) => transaction(() async {
    // Each edit gets a fresh snapshot ID, so a stale editor cannot overwrite a newer edit.
    final count = await (delete(localFoodLogs)..where((r) => r.id.equals(original.id))).go();
    if (count != 1) throw StateError('This entry changed. Reopen it in the meal log.');
    final key = const Uuid().v4();
    if (replacement != null) {
      final food = replacement['food'] as Json;
      final servings = (replacement['servings'] as num).toDouble();
      await into(localFoodLogs).insert(original.copyWith(
        id: key, nameSnapshot: food['name'], portionSnapshot: food['portion'], servings: servings,
        consumedAt: DateTime.parse(replacement['consumedAt']).toUtc(),
        nutrientsSnapshotJson: jsonEncode(scale(food['nutrients'], servings)),
        sourceJson: Value(jsonEncode(food)), note: Value(replacement['note']),
      ));
    } else if (original.plannedMealId != null) {
      await (update(localPlannedMeals)..where((r) =>
        r.id.equals(original.plannedMealId!) & r.status.equals('consumed'))).write(
        LocalPlannedMealsCompanion.custom(status: const Constant('planned'),
          revision: localPlannedMeals.revision + const Constant(1)));
    }
    await _queue('correctDiary', key, {
      'id': original.id, 'mutationId': key, 'replacement': replacement,
      'originalDay': plannerDate(original.consumedAt),
    });
  });

  Stream<List<LocalPlannedMeal>> watchMealsForDay(DateTime day) {
    final start = DateTime(day.year, day.month, day.day).toUtc();
    final end = DateTime(day.year, day.month, day.day + 1).toUtc();
    return (select(localPlannedMeals)
          ..where(
            (meal) =>
                meal.published.equals(true) & meal.scheduledAt.isBiggerOrEqualValue(start) &
                meal.scheduledAt.isSmallerThanValue(end),
          )
          ..orderBy([(meal) => OrderingTerm.asc(meal.scheduledAt)]))
        .watch();
  }

  Future<void> replaceDayMeals(
    List<LocalPlannedMealsCompanion> meals,
    DateTime day,
  ) => transaction(() async {
    final start = DateTime(day.year, day.month, day.day).toUtc();
    final end = DateTime(day.year, day.month, day.day + 1).toUtc();
    await (delete(localPlannedMeals)..where(
          (meal) =>
              meal.published.equals(true) & meal.scheduledAt.isBiggerOrEqualValue(start) &
              meal.scheduledAt.isSmallerThanValue(end),
        ))
        .go();
    await batch(
      (batch) => batch.insertAll(
        localPlannedMeals,
        meals,
        mode: InsertMode.insertOrReplace,
      ),
    );
  });

  Future<void> consumeMeal(LocalPlannedMeal meal, {double servings = 1}) =>
      transaction(() async {
        if (!meal.published || meal.status != 'planned') return;
        final logId = const Uuid().v4();
        final nutrients =
            (jsonDecode(meal.nutrientsJson) as Map<String, dynamic>).map(
              (key, value) =>
                  MapEntry(key, value is num ? value * servings : null),
            );
        final changed =
            await (update(localPlannedMeals)..where(
                  (row) =>
                      row.id.equals(meal.id) &
                      row.status.equals('planned') &
                      row.revision.equals(meal.revision),
                ))
                .write(
                  LocalPlannedMealsCompanion(
                    status: const Value('consumed'),
                    revision: Value(meal.revision + 1),
                  ),
                );
        if (changed == 0) return;
        await into(localFoodLogs).insert(
          LocalFoodLogsCompanion.insert(
            id: logId,
            plannedMealId: Value(meal.id),
            consumedAt: DateTime.now().toUtc(),
            nameSnapshot: meal.name,
            portionSnapshot: meal.portionDescription,
            nutrientsSnapshotJson: jsonEncode(nutrients),
            servings: servings,
          ),
        );
        await into(syncOutbox).insert(
          SyncOutboxCompanion.insert(
            id: const Uuid().v4(),
            operation: 'consumePlannedMeal',
            payloadJson: jsonEncode({
              'idempotencyKey': logId,
              'plannedMealId': meal.id,
              'consumedAt': DateTime.now().toUtc().toIso8601String(),
              'servings': servings,
              'revision': meal.revision,
            }),
          ),
        );
      });

  Future<void> logWeight(double kilograms, {String? note}) =>
      transaction(() async {
        final id = const Uuid().v4();
        final measuredAt = DateTime.now().toUtc();
        final payload = <String, Object>{
          'id': id,
          'idempotencyKey': id,
          'measuredAt': measuredAt.toIso8601String(),
          'kilograms': kilograms,
        };
        if (note != null) payload['note'] = note;
        await into(localWeighIns).insert(
          LocalWeighInsCompanion.insert(
            id: id,
            measuredAt: measuredAt,
            kilograms: kilograms,
            note: Value(note),
          ),
        );
        await into(syncOutbox).insert(
          SyncOutboxCompanion.insert(
            id: const Uuid().v4(),
            operation: 'logWeighIn',
            payloadJson: jsonEncode(payload),
          ),
        );
      });

  Stream<LocalWeighIn?> watchLatestWeight() {
    return (select(localWeighIns)
          ..orderBy([(row) => OrderingTerm.desc(row.measuredAt)])
          ..limit(1))
        .watchSingleOrNull();
  }
}

LazyDatabase _openConnection(String filename) => LazyDatabase(() async {
  final directory = await getApplicationDocumentsDirectory();
  return NativeDatabase.createInBackground(
    File(p.join(directory.path, filename)),
  );
});
