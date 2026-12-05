import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:dio/dio.dart' show DioException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../providers.dart';
import '../database/app_database.dart';
import '../services/api_service.dart';
import '../nutrition/food.dart';
import 'data.dart';

final healthRowsProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.healthSamples).watch();
});
final healthSettingsProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db
      .select(db.healthSettings)
      .watch()
      .map(
        (rows) => {for (final r in rows) r.key: jsonDecode(r.document) as Json},
      );
});
final healthProvider = Provider(
  (ref) =>
      HealthController(ref.watch(databaseProvider), ref.watch(apiProvider)),
);
final foregroundHealthProvider = Provider.autoDispose((ref) {
  final c = ref.watch(healthProvider);
  void refresh() {
    unawaited(c.onForeground().catchError((Object _) {}));
  }

  final observer = AppLifecycleListener(onResume: refresh);
  final timer = Timer(const Duration(seconds: 2), refresh);
  ref.onDispose(() {
    observer.dispose();
    timer.cancel();
  });
});

class HealthController {
  HealthController(this.db, this.api, {MethodChannel? channel})
    : bridge = channel ?? const MethodChannel('nourframe/health');
  final AppDatabase db;
  final ApiService api;
  final MethodChannel bridge;
  String get platform => Platform.isIOS ? 'healthKit' : 'healthConnect';
  String get platformName => Platform.isIOS ? 'Apple Health' : 'Health Connect';
  Future<void> _tail = Future.value();
  Future<T> _serial<T>(Future<T> Function() f) {
    final task = _tail.then((_) => f());
    _tail = task.then<void>((_) {}).catchError((Object _) {});
    return task;
  }

  Future<String> available() async {
    try {
      return await bridge.invokeMethod<String>('status') ?? 'unavailable';
    } on PlatformException {
      return 'unavailable';
    } on MissingPluginException {
      return 'unavailable';
    }
  }

  Future<void> settings() => bridge.invokeMethod('settings');
  Future<Json> config() => db.healthSetting('config');
  List<String> _selected(Json c) =>
      (c['categories'] as List? ?? []).cast<String>();
  Future<void> onForeground() => _serial(() async {
    final c = await config();
    if (c['removeConsent'] != null) await _removePending(c);
    final selected = _selected(c);
    if (selected.isNotEmpty) {
      final due =
          DateTime.now().millisecondsSinceEpoch -
              (c['lastAttempt'] as int? ?? 0) >
          15 * 60000;
      if (due || await _permissionsChanged(c, selected)) await _read();
    }
    final h = await db.healthSetting('hevy');
    if (h['disconnectPending'] != null || h['connected'] == true) {
      await _loadHevy();
    }
  });
  Future<bool> _permissionsChanged(Json config, List<String> selected) async {
    if (platform != 'healthConnect' || await available() != 'available') {
      return false;
    }
    final granted = await bridge.invokeListMethod<String>('granted') ?? [];
    return selected.any(
      (k) =>
          granted.contains(k) ==
          (config['coverage']?[k] == 'Permission denied'),
    );
  }

  Future<void> select(List<String> selected) => _serial(() async {
    var c = await config();
    final old = _selected(c);
    final removed = old.where((k) => !selected.contains(k)).toList();
    if ((removed.isNotEmpty || selected.any((k) => !old.contains(k))) &&
        c['consent'] != null) {
      c['removeConsent'] = c.remove('consent');
    }
    c['categories'] = selected;
    c['coverage'] = {
      for (final k in selected) k: c['coverage']?[k] ?? 'Ready to import',
    };
    await db.transaction(() async {
      for (final k in removed) {
        await db.replaceHealthSamples(k, []);
      }
      await db.putHealthSetting('config', c);
    });
    await _removePending(c);
    if (selected.isEmpty) return;
    await bridge.invokeMethod('request', {'categories': selected});
    await _read();
  });
  Future<void> read() => _serial(_read);
  Future<void> _read() async {
    final c = await config(), selected = _selected(c);
    await _removePending(c);
    if (selected.isEmpty) return;
    final now = DateTime.now(),
        start = DateTime(now.year, now.month, now.day - 27),
        coverage = <String, String>{};
    if (await available() != 'available') {
      await db.putHealthSetting('config', {
        ...c,
        'lastAttempt': now.millisecondsSinceEpoch,
        'coverage': {for (final k in selected) k: 'Unavailable · cached'},
      });
      return;
    }
    for (final metric in selected) {
      try {
        final v = await bridge.invokeMapMethod<String, dynamic>('read', {
          'metric': metric,
          'from': start.millisecondsSinceEpoch,
          'to': now.millisecondsSinceEpoch,
        });
        if (v == null) throw StateError('Interrupted');
        final rows = <HealthSample>[
          for (final x in v['records'] as List)
            HealthSample(
              metric: metric,
              source: x['source'],
              externalId: x['id'],
              startMs: x['start'],
              endMs: x['end'],
              amount: (x['value'] as num).toDouble(),
              label: x['label'] ?? '',
            ),
        ];
        await db.replaceHealthSamples(metric, rows);
        coverage[metric] = v['status'] == 'denied'
            ? 'Permission denied'
            : rows.isEmpty
            ? 'No readable data'
            : 'Imported';
      } on PlatformException catch (e) {
        if (e.code == 'denied') {
          await db.replaceHealthSamples(metric, []);
          coverage[metric] = 'Permission denied';
        } else {
          coverage[metric] = 'Unavailable · cached';
        }
      } catch (_) {
        coverage[metric] = 'Unavailable · cached';
      }
    }
    c['lastAttempt'] = now.millisecondsSinceEpoch;
    c['coverage'] = coverage;
    await db.putHealthSetting('config', c);
    if (c['consent'] != null) await _upload(c);
  }

  Future<void> _removePending(Json c) async {
    if (c['removeConsent'] == null) return;
    try {
      await api.activityRequest(
        'backup/${c['removeConsent']}',
        method: 'DELETE',
      );
      c.remove('removeConsent');
      await db.putHealthSetting('config', c);
    } on DioException {
      /* Retry on next foreground or sync. */
    }
  }

  Future<void> backup(bool enable) => _serial(() async {
    final c = await config();
    if (!enable) {
      if (c['consent'] != null) c['removeConsent'] = c.remove('consent');
      await db.putHealthSetting('config', c);
      await _removePending(c);
      return;
    }
    final selected = _selected(c);
    if (selected.isEmpty) throw StateError('Select categories first.');
    await _removePending(c);
    if (c['removeConsent'] != null) {
      throw StateError('Reconnect to remove the previous server copy.');
    }
    c['device'] ??= const Uuid().v4();
    await db.putHealthSetting('config', c);
    final res = await api.activityRequest(
      'backup/enable',
      method: 'POST',
      body: {
        'platform': platform,
        'device': c['device'],
        'categories': selected,
      },
    );
    c['consent'] = res['consent'];
    await db.putHealthSetting('config', c);
    await _upload(c);
  });
  Future<void> _upload(Json c) async {
    final now = DateTime.now(),
        rows = await db.select(db.healthSamples).get(),
        selected = _selected(c);
    final days = ActivityDays(
      rows
          .where(
            (r) =>
                selected.contains(r.metric) &&
                c['coverage']?[r.metric] != 'Unavailable · cached',
          )
          .toList(),
      since: DateTime(now.year, now.month, now.day - 27),
      until: now,
    ).mirror;
    try {
      await api.activityRequest(
        'backup',
        method: 'PUT',
        body: {'consent': c['consent'], 'days': days},
      );
      c['backupStatus'] = 'Synced';
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) {
        c.remove('consent');
        c['backupStatus'] = 'Replaced or removed';
      } else {
        c['backupStatus'] = 'Waiting for server';
      }
    }
    await db.putHealthSetting('config', c);
  }

  Future<Json> serverCopy() => api.activityRequest('backup');
  Future<void> deleteServerCopy(String token) => _serial(() async {
    final c = await config();
    if (c['consent'] == token) c.remove('consent');
    c['removeConsent'] = token;
    await db.putHealthSetting('config', c);
    await _removePending(c);
  });
  Future<void> clearDevice() => _serial(() async {
    final c = await config();
    final clean = <String, dynamic>{
      'categories': <String>[],
      if (c['consent'] != null || c['removeConsent'] != null)
        'removeConsent': c['consent'] ?? c['removeConsent'],
    };
    await db.transaction(() async {
      await db.delete(db.healthSamples).go();
      await db.putHealthSetting('config', clean);
    });
    await _removePending(clean);
  });
  Future<void> revoke() async {
    await clearDevice();
    await bridge.invokeMethod('revoke');
  }

  Future<void> loadHevy() => _serial(_loadHevy);
  Future<void> _loadHevy() async {
    final pending = (await db.healthSetting('hevy'))['disconnectPending'];
    final status = pending == null
        ? await api.activityRequest('hevy')
        : await api.activityRequest(
            'hevy?generation=$pending',
            method: 'DELETE',
          );
    if (status['connected'] != true) {
      await db.transaction(() async {
        await db.putHealthSetting('hevy', status);
        await db.putHealthSetting('training', {});
      });
      return;
    }
    final catalog = await api.activityRequest('hevy/catalog');
    await db.transaction(() async {
      await db.putHealthSetting('hevy', status);
      await db.putHealthSetting('training', catalog);
    });
  }

  Future<void> connect(String key) => _serial(() async {
    await api.activityRequest(
      'hevy/connect',
      method: 'POST',
      body: {'key': key},
    );
    await _loadHevy();
    await _syncHevy();
  });
  Future<String> authorize() async =>
      (await api.activityRequest('hevy/authorize', method: 'POST'))['url'];
  Future<void> syncHevy() => _serial(_syncHevy);
  Future<void> _syncHevy() async {
    await api.activityRequest('hevy/sync', method: 'POST');
    await _loadHevy();
  }

  Future<void> shareHevy(bool v) => _serial(() async {
    await api.activityRequest(
      'hevy/sharing',
      method: 'PUT',
      body: {'share': v},
    );
    await _loadHevy();
  });
  Future<void> disconnect() => _serial(() async {
    final state = await db.healthSetting('hevy'),
        generation = state['generation'];
    if (generation == null) {
      throw StateError('Refresh the connection before disconnecting.');
    }
    await db.transaction(() async {
      await db.putHealthSetting('training', {});
      await db.putHealthSetting('hevy', {
        'connected': false,
        'disconnectPending': generation,
      });
    });
    try {
      await _loadHevy();
    } on DioException {
      // The local copy is gone. Retry this specific connection on the next foreground.
    }
  });
  Future<Json> export() async {
    return {
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'platform': platform,
      'deviceRecords': [
        for (final r in await db.select(db.healthSamples).get()) r.toJson(),
      ],
      'hevy': (await db.healthSetting('training'))['records'] ?? [],
    };
  }
}
