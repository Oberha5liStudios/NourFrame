import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthos/src/database/app_database.dart';
import 'package:healthos/src/health/controller.dart';
import 'package:healthos/src/health/data.dart';
import 'package:healthos/src/nutrition/food.dart';
import 'package:healthos/src/services/api_service.dart';

class _Api extends Fake implements ApiService {
  final calls = <String>[];
  Json? upload;
  bool offline = false;
  @override
  Future<Json> activityRequest(
    String path, {
    String method = 'GET',
    Json? body,
  }) async {
    calls.add('$method $path');
    if (offline) throw DioException(requestOptions: RequestOptions(path: path));
    if (path == 'backup/enable') return {'consent': 'test-consent'};
    if (path == 'backup' && method == 'PUT') upload = body;
    return {};
  }
}

HealthSample sample(
  String metric,
  String source,
  DateTime from,
  DateTime to, {
  double value = 0,
}) => HealthSample(
  metric: metric,
  source: source,
  externalId: '$metric/$from',
  startMs: from.millisecondsSinceEpoch,
  endMs: to.millisecondsSinceEpoch,
  amount: value,
  label: '',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('overlapping sleep and workouts use elapsed minutes and retain source attribution', () {
    final bed = DateTime(2026, 1, 2, 22),
        midnight = DateTime(2026, 1, 3),
        wake = DateTime(2026, 1, 3, 6);
    final rows = [
      sample('sleep', 'Watch', bed, wake),
      sample('sleep', 'Phone', midnight, wake),
      sample('workouts', 'Watch', bed, midnight),
      sample(
        'workouts',
        'Phone',
        bed.add(const Duration(minutes: 6)),
        midnight,
      ),
      sample('workouts', 'Phone', wake, wake.add(const Duration(minutes: 30))),
    ];
    final days = ActivityDays(rows, until: DateTime(2026, 1, 4));
    expect(days.values['2026-01-02']?['sleep'], 120);
    expect(days.values['2026-01-03']?['sleep'], 360);
    expect(
      days.mirror
          .where((d) => d['day'] == '2026-01-03' && d['metric'] == 'sleep')
          .single['source'],
      'Phone, Watch',
    );
    final cache = {
      'records': [
        {
          'kind': 'workout',
          'document': {
            'title': 'Resistance',
            'start_time': bed.toUtc().toIso8601String(),
            'end_time': midnight.toUtc().toIso8601String(),
            'exercises': [
              {
                'sets': [
                  {'reps': 5, 'weight_kg': 40},
                ],
              },
            ],
          },
        },
      ],
    };
    final result = sessions(rows, cache);
    expect(result.map((w) => w.source), ['Phone', 'Hevy']);
    expect(result.last.volume, 200);
    final manual = LocalWeighIn(
      id: 'm',
      revision: 1,
      measuredAt: wake,
      kilograms: 74,
      note: '',
    );
    expect(
      combinedWeights(
        [manual],
        [sample('weight', 'Scale', wake, wake, value: 74)],
        {
          'records': [
            {
              'kind': 'measurement',
              'document': {'date': '2026-01-03', 'weight_kg': 74},
            },
          ],
        },
      ).single.id,
      'm',
    );
  });

  test('selected records stay local, revocation clears readings, and offline deletion is retried', () async {
    final db = AppDatabase(NativeDatabase.memory()), api = _Api();
    const channel = MethodChannel('nourframe/health-test');
    final controller = HealthController(db, api, channel: channel);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(db.close);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final requested = <String>[];
    final start = DateTime.now()
        .subtract(const Duration(minutes: 1))
        .millisecondsSinceEpoch;
    var allowed = true, unavailable = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'request':
          requested.addAll(
            (call.arguments['categories'] as List).cast<String>(),
          );
          return requested;
        case 'status':
          return 'available';
        case 'granted':
          return allowed ? ['steps'] : [];
        case 'read':
          expect(call.arguments['metric'], 'steps');
          if (unavailable) throw PlatformException(code: 'unavailable');
          return {
            'status': allowed ? 'ok' : 'denied',
            'records': allowed
                ? [
                    {
                      'source': 'Fixture',
                      'id': 'stable',
                      'start': start,
                      'end': start,
                      'value': 42,
                    },
                  ]
                : [],
          };
        default:
          throw StateError(call.method);
      }
    });
    await controller.select(['steps']);
    await controller.read();
    expect(requested, ['steps']);
    expect(api.calls, isEmpty);
    expect((await db.select(db.healthSamples).get()).single.amount, 42);
    unavailable = true;
    await controller.read();
    expect(
      (await controller.config())['coverage']['steps'],
      'Unavailable · cached',
    );
    expect((await db.select(db.healthSamples).get()).single.amount, 42);
    unavailable = false;
    await controller.read();
    await controller.backup(true);
    expect(api.upload?['days'], [
      {
        'day': dateKey(at(start)),
        'metric': 'steps',
        'value': 42,
        'source': 'Fixture',
      },
    ]);
    expect(
      (api.upload?['days'] as List).single.containsKey('externalId'),
      false,
    );
    allowed = false;
    await controller.onForeground();
    expect(await db.select(db.healthSamples).get(), isEmpty);
    expect(
      (await controller.config())['coverage']['steps'],
      'Permission denied',
    );
    expect(api.upload?['days'], isEmpty);
    api.offline = true;
    await controller.clearDevice();
    expect((await controller.config())['removeConsent'], 'test-consent');
    api.offline = false;
    await controller.onForeground();
    expect((await controller.config()).containsKey('removeConsent'), false);
    expect(api.calls.last, 'DELETE backup/test-consent');
  });

  test('offline Hevy disconnect clears local training and retries only the original link', () async {
    final db = AppDatabase(NativeDatabase.memory()),
        api = _Api()..offline = true;
    addTearDown(db.close);
    final c = HealthController(db, api);
    await db.putHealthSetting('hevy', {
      'generation': 'original',
      'connected': true,
    });
    await db.putHealthSetting('training', {
      'records': [
        {'kind': 'exercise'},
      ],
    });
    await c.disconnect();
    expect(await db.healthSetting('training'), isEmpty);
    expect((await db.healthSetting('hevy'))['disconnectPending'], 'original');
    api.offline = false;
    await c.onForeground();
    expect(api.calls.last, 'DELETE hevy?generation=original');
    expect(
      (await db.healthSetting('hevy')).containsKey('disconnectPending'),
      false,
    );
  });
}
