part of 'app_database.dart';

class WellnessEntries extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get day => text()();
  IntColumn get revision => integer()();
  TextColumn get document => text().nullable()();
  TextColumn get conflict => text().nullable()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('WalkFix')
class WalkFixes extends Table {
  TextColumn get walkId => text()();
  IntColumn get stamp => integer()();
  IntColumn get leg => integer()();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  RealColumn get altitude => real().nullable()();
  @override
  Set<Column<Object>> get primaryKey => {walkId, stamp};
}

extension WellnessData on WellnessEntry {
  Json get data => document == null ? {} : jsonDecode(document!) as Json;
}

extension WellnessStore on AppDatabase {
  Future<WellnessEntry?> wellnessEntry(String id) => (select(
    wellnessEntries,
  )..where((r) => r.id.equals(id))).getSingleOrNull();
  Future<List<WalkFix>> routeFixes(String id) =>
      (select(walkFixes)
            ..where((r) => r.walkId.equals(id))
            ..orderBy([(r) => OrderingTerm.asc(r.stamp)]))
          .get();

  Future<void> saveWellness(
    String kind,
    String id,
    String day,
    Json? data, {
    int? expected,
  }) => transaction(() async {
    final row = await wellnessEntry(id), revision = row?.revision ?? 0;
    if (row?.conflict != null || expected != null && expected != revision) {
      throw StateError('This entry changed. Reopen it before saving.');
    }
    final value = data == null ? null : {...data, 'kind': kind},
        key = const Uuid().v4();
    if (kind == 'walk' &&
        row != null &&
        (value?['route'] == null || value?['shareSummary'] != true)) {
      for (final item in await wellnessQueue()) {
        final queued = jsonDecode(item.payloadJson) as Json;
        if (queued['id'] != id) continue;
        final old = queued['value'] as Json?;
        if (old == null ||
            !(old['route'] != null && value?['route'] == null ||
                old['shareSummary'] == true &&
                    value?['shareSummary'] != true)) {
          continue;
        }
        // Redact earlier pending writes too. The last mutation carries the current consent.
        old.remove('route');
        old['shareSummary'] = false;
        queued['supersedes'] ??= queued['mutationId'];
        queued['mutationId'] = const Uuid().v4();
        await (update(syncOutbox)..where((q) => q.id.equals(item.id))).write(
          SyncOutboxCompanion(payloadJson: Value(jsonEncode(queued))),
        );
      }
    }
    await into(wellnessEntries).insertOnConflictUpdate(
      WellnessEntriesCompanion.insert(
        id: id,
        kind: kind,
        day: day,
        revision: revision + 1,
        document: Value(value == null ? null : jsonEncode(value)),
        conflict: const Value(null),
      ),
    );
    await _queue('wellness', key, {
      'id': id,
      'kind': kind,
      'day': day,
      'revision': revision,
      'mutationId': key,
      'value': value,
    });
    if (kind == 'walk' && value == null) {
      await (delete(walkFixes)..where((r) => r.walkId.equals(id))).go();
    }
  });
  Future<List<SyncOutboxData>> wellnessQueue() =>
      (select(syncOutbox)
            ..where((r) => r.operation.equals('wellness'))
            ..orderBy([(r) => OrderingTerm.asc(r.rowId)]))
          .get();
  Future<void> acceptWellness(Json r) =>
      into(wellnessEntries).insertOnConflictUpdate(
        WellnessEntriesCompanion.insert(
          id: r['id'],
          kind: r['kind'],
          day: r['day'],
          revision: r['revision'],
          document: Value(r['value'] == null ? null : jsonEncode(r['value'])),
          conflict: const Value(null),
        ),
      );
  Future<void> mergeWellness(
    List<Json> rows,
    int cursor,
  ) => transaction(() async {
    final pending = {
      for (final x in await wellnessQueue()) jsonDecode(x.payloadJson)['id'],
    };
    for (final r in rows) {
      if (pending.contains(r['id'])) continue;
      final current = await wellnessEntry(r['id']);
      if (current != null && current.revision >= r['revision']) continue;
      await acceptWellness(r);
      if (r['kind'] == 'walk' && r['value'] == null) {
        await (delete(walkFixes)..where((w) => w.walkId.equals(r['id']))).go();
      }
    }
    await putHealthSetting('wellnessCursor', {'cursor': cursor});
  });
  Future<void> resolveWellness(WellnessEntry local, bool keep) =>
      transaction(() async {
        final row = await wellnessEntry(local.id);
        if (row?.conflict == null || row!.revision != local.revision) return;
        final remote = jsonDecode(row.conflict!) as Json;
        for (final item in await wellnessQueue()) {
          if (jsonDecode(item.payloadJson)['id'] == row.id) {
            await (delete(syncOutbox)..where((r) => r.id.equals(item.id))).go();
          }
        }
        await acceptWellness(remote);
        if (keep) {
          await saveWellness(
            row.kind,
            row.id,
            row.day,
            row.document == null ? null : row.data,
          );
        }
        if (!keep && remote['value'] == null && row.kind == 'walk') {
          await (delete(walkFixes)..where((p) => p.walkId.equals(row.id))).go();
        }
      });
}
