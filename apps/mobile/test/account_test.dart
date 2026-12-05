import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthos/src/database/app_database.dart';

void main() {
  test('device export preserves offline records, precise routes and files while excluding server consent tokens', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final folder = await Directory.systemTemp.createTemp(
      'nourframe-account-test',
    );
    addTearDown(() async {
      await db.close();
      await folder.delete(recursive: true);
    });
    await db.saveWellness('water', 'fixture', '2026-02-01', {
      'ml': 250,
      'at': '2026-02-01T08:00:00Z',
    });
    await db.putHealthSetting('config', {
      'categories': ['steps'],
      'device': 'private-installation',
      'consent': 'private-consent',
    });
    await db
        .into(db.walkFixes)
        .insert(
          const WalkFix(
            walkId: 'fixture',
            stamp: 12,
            leg: 1,
            latitude: 1,
            longitude: 2,
          ),
        );
    final file = File('${folder.path}/device.ndjson'), sink = file.openWrite();
    try {
      await db.exportDevice(sink);
    } finally {
      await sink.close();
    }
    final lines = (await file.readAsLines()).map(jsonDecode).toList();
    expect(lines.first['source'], 'device');
    expect(lines.last['complete'], true);
    expect(
      lines.singleWhere(
        (r) => r['collection'] == 'wellness_entries',
      )['data']['document']['ml'],
      250,
    );
    expect(
      lines.singleWhere((r) => r['collection'] == 'walk_fixes')['data']['leg'],
      1,
    );
    expect(
      lines.singleWhere(
        (r) => r['collection'] == 'health_settings',
      )['data']['document']['categories'],
      ['steps'],
    );
    final raw = await file.readAsString();
    expect(raw.contains('private-installation'), false);
    expect(raw.contains('private-consent'), false);
    expect(raw.contains('sync_outbox'), false);
    expect(await db.select(db.localFoodLogs).get(), isEmpty);
  });
}
