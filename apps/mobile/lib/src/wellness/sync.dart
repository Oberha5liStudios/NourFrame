import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../nutrition/food.dart';
import '../providers.dart';
import '../services/api_service.dart';
import 'model.dart';

final wellnessRowsProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.wellnessEntries).watch();
});
final wellnessHistoryProvider = Provider(
  (ref) => WellnessHistory(ref.watch(wellnessRowsProvider).value ?? []),
);
final wellnessSyncProvider = Provider(
  (ref) => WellnessSync(ref.watch(databaseProvider), ref.watch(apiProvider)),
);

class WellnessSync {
  WellnessSync(this.db, this.api);
  final AppDatabase db;
  final ApiService api;
  Future<void>? _active;
  Future<void> run() => _active ??= _run().whenComplete(() => _active = null);
  Future<void> _run() async {
    for (final item in await db.wellnessQueue()) {
      final entityId = jsonDecode(item.payloadJson)['id'] as String;
      if ((await db.wellnessEntry(entityId))?.conflict != null) continue;
      final latest = await (db.select(
        db.syncOutbox,
      )..where((r) => r.id.equals(item.id))).getSingleOrNull();
      if (latest == null) continue;
      final q = jsonDecode(latest.payloadJson) as Json;
      try {
        await api.activityRequest('wellness', method: 'POST', body: q);
        await (db.delete(
          db.syncOutbox,
        )..where((r) => r.id.equals(item.id))).go();
      } on DioException catch (e) {
        if (e.response?.statusCode != 409) rethrow;
        final entry = (await api.activityRequest(
          'wellness/${q['id']}',
        ))['entry'];
        if (entry == null) rethrow;
        await (db.update(
          db.wellnessEntries,
        )..where((r) => r.id.equals(q['id']))).write(
          WellnessEntriesCompanion(conflict: Value(jsonEncode(entry))),
        );
      }
    }
    var cursor = (await db.healthSetting('wellnessCursor'))['cursor'] ?? 0;
    while (true) {
      final feed = await api.activityRequest('wellness?after=$cursor');
      final rows = (feed['rows'] as List).cast<Json>();
      if (rows.isNotEmpty || feed['cursor'] != cursor) {
        cursor = feed['cursor'];
        await db.mergeWellness(rows, cursor);
      }
      if (feed['more'] != true) break;
    }
  }
}
