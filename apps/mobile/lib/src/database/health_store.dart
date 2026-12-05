part of 'app_database.dart';

class HealthSamples extends Table {
  TextColumn get metric => text()();
  TextColumn get source => text()();
  TextColumn get externalId => text()();
  IntColumn get startMs => integer()();
  IntColumn get endMs => integer()();
  RealColumn get amount => real()();
  TextColumn get label => text()();
  @override
  Set<Column<Object>> get primaryKey => {metric, source, externalId};
}

class HealthSettings extends Table {
  TextColumn get key => text()();
  TextColumn get document => text()();
  @override
  Set<Column<Object>> get primaryKey => {key};
}

extension HealthStore on AppDatabase {
  Future<Json> healthSetting(String key) async {
    final row = await (select(
      healthSettings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row == null ? {} : jsonDecode(row.document) as Json;
  }

  Future<void> putHealthSetting(String key, Json doc) => into(
    healthSettings,
  ).insertOnConflictUpdate(HealthSetting(key: key, document: jsonEncode(doc)));
  Future<void> replaceHealthSamples(String metric, List<HealthSample> rows) =>
      transaction(() async {
        await (delete(
          healthSamples,
        )..where((s) => s.metric.equals(metric))).go();
        await batch((b) => b.insertAllOnConflictUpdate(healthSamples, rows));
      });
}
