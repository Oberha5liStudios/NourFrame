part of 'app_database.dart';

const progressKinds = {
  'log_body_composition': 'composition',
  'log_body_measurement': 'measurement',
  'create_weekly_check_in': 'checkin',
  'save_progress_goal': 'goal',
  'set_diary_completeness': 'day',
  'save_coaching_review': 'review',
  'propose_nutrition_target_update': 'proposal',
};

extension ProgressStore on AppDatabase {
  Future<void> putProgress(
    String id,
    String kind,
    String day,
    int revision,
    Json value,
  ) => into(progressRecords).insertOnConflictUpdate(
    ProgressRecord(
      id: id,
      kind: kind,
      day: day,
      revision: revision,
      document: jsonEncode({
        '_recordedAt': DateTime.now().toUtc().toIso8601String(),
        ...value,
      }),
    ),
  );
  Future<void> saveProgress(
    String action,
    String date,
    Json value, {
    String? recordId,
    int revision = 0,
    String zone = 'UTC',
  }) => transaction(() async {
    final id = recordId ?? plannerId(),
        key = plannerId(),
        kind = progressKinds[action]!;
    final row = await (select(
      progressRecords,
    )..where((e) => e.id.equals(id))).getSingleOrNull();
    if ((row?.revision ?? 0) != revision) {
      throw StateError('Record changed. Reopen the editor.');
    }
    await putProgress(id, kind, date, revision + 1, {
      ...value,
      if (kind == 'proposal') 'status': 'pending',
      if (kind == 'review' || kind == 'proposal') 'source': 'personal',
    });
    await _queue('progress', key, {
      'action': action,
      'input': {
        'id': id,
        'date': date,
        'timeZone': zone,
        'value': value,
        'revision': revision,
        'mutationId': key,
      },
    });
  });
  Future<void> progressWeight(
    DateTime at,
    double kg,
    String note, {
    LocalWeighIn? existing,
    bool remove = false,
  }) => transaction(() async {
    final id = existing?.id ?? plannerId(), key = plannerId();
    final row = await (select(
      localWeighIns,
    )..where((w) => w.id.equals(id))).getSingleOrNull();
    if (row?.revision != existing?.revision) {
      throw StateError('Weight changed. Reopen the editor.');
    }
    if (remove) {
      await (delete(localWeighIns)..where((w) => w.id.equals(id))).go();
    } else {
      await into(localWeighIns).insertOnConflictUpdate(
        LocalWeighIn(
          id: id,
          measuredAt: at.toUtc(),
          kilograms: kg,
          note: note,
          revision: (existing?.revision ?? 0) + 1,
        ),
      );
    }
    await _queue('progress', key, {
      'action': remove ? 'delete_weigh_in' : 'update_weigh_in',
      'input': {
        'id': id,
        'mutationId': key,
        'revision': existing?.revision ?? 0,
        'date': plannerDate(at),
        if (!remove)
          'value': {
            'measuredAt': at.toUtc().toIso8601String(),
            'kilograms': kg,
            'note': note,
          },
      },
    });
  });
  Future<String> attachProgress(
    String date,
    String kind,
    String mime,
    Uint8List bytes,
  ) => transaction(() async {
    final id = plannerId();
    await putProgress(id, kind, date, 1, {
      'id': id,
      'mime': mime,
      'bytes': bytes.length,
      'local': true,
    });
    await into(progressFiles).insert(ProgressFile(id: id, bytes: bytes));
    await _queue('progressFile', id, {'id': id, 'date': date, 'kind': kind});
    return id;
  });
  Future<void> mergeProgress(Json data) => transaction(() async {
    // A pull can finish after another offline edit was queued.
    final queue = await select(syncOutbox).get();
    final pending = <String>{
      for (final q in queue)
        if (['progress', 'progressFile', 'logWeighIn'].contains(q.operation))
          (jsonDecode(q.payloadJson)['input']?['id'] ??
                  jsonDecode(q.payloadJson)['id'])
              as String,
    };
    pending.addAll(
      queue.where((q) => q.operation == 'targets').map((q) => 'target-${q.id}'),
    );
    final weights = (data['weights'] as List).cast<Json>(),
        ids = weights.map((w) => w['id'] as String).toSet();
    for (final w in await select(localWeighIns).get()) {
      if (!pending.contains(w.id) &&
          !ids.contains(w.id) &&
          plannerDate(w.measuredAt).compareTo(data['date']) <= 0) {
        await (delete(localWeighIns)..where((r) => r.id.equals(w.id))).go();
      }
    }
    for (final w in weights) {
      if (!pending.contains(w['id'])) {
        await into(localWeighIns).insertOnConflictUpdate(
          LocalWeighIn(
            id: w['id'],
            revision: w['revision'],
            measuredAt: DateTime.parse(w['measuredAt']),
            kilograms: (w['kilograms'] as num).toDouble(),
            note: w['note'],
          ),
        );
      }
    }
    final entries = (data['entries'] as List).cast<Json>(),
        remote = entries.map((e) => e['id']).toSet();
    for (final row in await select(progressRecords).get()) {
      if (!['cache', 'conflict', 'preference'].contains(row.kind) &&
          row.day.compareTo(data['date']) <= 0 &&
          !pending.contains(row.id) &&
          !remote.contains(row.id)) {
        await (delete(progressRecords)..where((r) => r.id.equals(row.id))).go();
      }
    }
    for (final e in entries) {
      if (!pending.contains(e['id'])) {
        await putProgress(e['id'], e['kind'], e['date'], e['revision'], {
          ...e['value'],
          if (e['recordedAt'] != null) '_recordedAt': e['recordedAt'],
        });
      }
    }
    await putProgress('summary', 'cache', data['date'], 1, {
      for (final k in ['daily', 'energy', 'week', 'month', 'history'])
        k: data[k],
    });
  });
}
