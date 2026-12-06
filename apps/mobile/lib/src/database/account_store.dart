part of 'app_database.dart';

// Keep authentication material, installation IDs, server consent tokens and replay envelopes out of exports.
extension DeviceAccount on AppDatabase {
  Future<void> removeLegacyReportPreviews() async {
    final directory = await getTemporaryDirectory();
    final reports = await (select(
      progressRecords,
    )..where((r) => r.kind.equals('report'))).get();
    for (final report in reports) {
      if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(report.id)) continue;
      final old = File(p.join(directory.path, '${report.id}.pdf'));
      if (await old.exists()) await old.delete();
    }
  }

  Future<void> exportDevice(IOSink sink) => transaction(() async {
    sink.writeln(
      jsonEncode({
        'format': 'nourframe-ndjson-v1',
        'source': 'device',
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    for (final table in allTables) {
      final name = table.actualTableName;
      if (name == 'sync_outbox') continue;
      final batchSize = name == 'progress_files' ? 1 : 16;
      int cursor = 0;
      while (true) {
        final rows = await customSelect(
          'SELECT rowid AS nf_cursor,* FROM "$name" WHERE rowid > ? ORDER BY rowid LIMIT ?',
          variables: [Variable.withInt(cursor), Variable.withInt(batchSize)],
        ).get();
        if (rows.isEmpty) break;
        for (final r in rows) {
          final data = Map<String, dynamic>.from(r.data);
          cursor = data.remove('nf_cursor') as int;
          if (name == 'health_settings' &&
              !{
                'config',
                'hevy',
                'categories',
                'activeWalk',
                'training',
                'permission',
                'permissions',
              }.contains(data['key'])) {
            continue;
          }
          for (final field in data.keys.toList()) {
            if (data[field] is String &&
                (field.endsWith('_json') || field == 'document')) {
              data[field] = jsonDecode(data[field] as String);
            }
          }
          if (name == 'health_settings' && data['key'] == 'config') {
            final config = data['document'] as Map;
            for (final k in ['consent', 'removeConsent', 'device']) {
              config.remove(k);
            }
          }
          if (name == 'wellness_entries') data.remove('conflict');
          if (data['bytes'] is Uint8List) {
            data['bytes'] = base64Encode(data['bytes']);
          }
          sink.writeln(jsonEncode({'collection': name, 'data': data}));
        }
        await sink.flush();
      }
    }
    sink.writeln('{"complete":true}');
  });
}

Future<void> eraseAccountFiles(String filename) async {
  if (filename != 'healthos.sqlite' &&
      !RegExp(r'^nutrition-[0-9a-f-]{36}\.sqlite$').hasMatch(filename)) {
    throw StateError('Invalid database filename');
  }
  final directory = await getApplicationDocumentsDirectory();
  for (final suffix in ['', '-wal', '-shm', '-journal']) {
    final f = File(p.join(directory.path, filename + suffix));
    if (await f.exists()) await f.delete();
  }
  final cache = await getTemporaryDirectory();
  final accountCache = Directory(p.join(cache.path, 'nourframe-$filename'));
  if (await accountCache.exists()) await accountCache.delete(recursive: true);
  for (final name in [
    'Tamble-device.ndjson',
    'Tamble-server.ndjson',
    'Tamble-health.json',
    'NourFrame-device.ndjson',
    'NourFrame-server.ndjson',
    'NourFrame-health.json',
  ]) {
    final copy = File(p.join(cache.path, 'share_plus', name));
    if (await copy.exists()) await copy.delete();
  }
}
