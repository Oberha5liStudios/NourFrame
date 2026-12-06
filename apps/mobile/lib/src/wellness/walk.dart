import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../health/data.dart';
import '../nutrition/food.dart';
import '../providers.dart';
import '../services/notification_service.dart';

final recorderProvider = Provider((ref) {
  final r = WalkRecorder(ref.watch(databaseProvider));
  ref.onDispose(r.dispose);
  return r;
});

class WalkRecorder extends ChangeNotifier {
  WalkRecorder(this.db) {
    ready = _serial(_restore);
  }
  final AppDatabase db;
  late final Future<void> ready;
  Json state = {};
  List<WalkFix> points = [];
  String? problem;
  bool _closed = false;
  Future<void> _tail = Future.value();
  StreamSubscription<Position>? _positions;
  Timer? _clock;
  int _generation = 0;
  int get now => DateTime.now().millisecondsSinceEpoch;
  bool get running => state['status'] == 'recording';
  bool get hasWalk => state['id'] != null;
  int get activeMs =>
      (state['bank'] as int? ?? 0) +
      (running ? math.max(0, now - (state['since'] as int)) : 0);
  double get meters => (state['meters'] as num? ?? 0).toDouble();
  double? get currentSpeed =>
      running && now - (state['speedAt'] as int? ?? 0) < 20000
      ? (state['speed'] as num?)?.toDouble()
      : null;
  void _notify() {
    if (!_closed) notifyListeners();
  }

  Future<T> _serial<T>(Future<T> Function() f) {
    final task = _tail.then((_) => f());
    _tail = task.then<void>((_) {}).catchError((Object _) {});
    return task;
  }

  Future<void> _save() => db.putHealthSetting('activeWalk', state);
  Future<void> _restore() async {
    state = await db.healthSetting('activeWalk');
    if (!hasWalk) return;
    if (running) {
      state['bank'] =
          (state['bank'] as int) +
          math.max(0, (state['checkpoint'] as int) - (state['since'] as int));
      state['status'] = 'paused';
      await _save();
      problem = 'Recording was interrupted. Resume when you are ready.';
    }
    points = await db.routeFixes(state['id']);
    _notify();
  }

  Future<void> _permission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Turn on location services to record a walk.');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm != LocationPermission.always &&
        perm != LocationPermission.whileInUse) {
      throw StateError(
        'Allow location while using Tamble in the app permissions to record your route.',
      );
    }
  }

  Future<void> start() => _serial(() async {
    if (hasWalk || _closed) return;
    await _permission();
    if (_closed) return;
    if (Platform.isAndroid &&
        (await db.healthSetting('walkNotifications'))['asked'] != true) {
      await NotificationService.instance.requestPermission();
      await db.putHealthSetting('walkNotifications', {'asked': true});
    }
    if (_closed) return;
    final t = now;
    state = {
      'id': const Uuid().v4(),
      'start': t,
      'bank': 0,
      'meters': 0.0,
      'leg': 0,
    };
    points = [];
    await _record(t);
  });
  Future<void> resume() => _serial(() async {
    if (!hasWalk || running || _closed) return;
    await _permission();
    if (!_closed) await _record(now);
  });
  Future<void> _record(int t) async {
    final generation = ++_generation;
    state.addAll({
      'status': 'recording',
      'since': t,
      'checkpoint': t,
      'leg': (state['leg'] as int) + 1,
      'altAnchor': null,
      'speed': null,
    });
    await _save();
    problem = null;
    final settings = Platform.isAndroid
        ? AndroidSettings(
            forceLocationManager: true,
            accuracy: LocationAccuracy.high,
            distanceFilter: 4,
            intervalDuration: const Duration(seconds: 5),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Tamble walk in progress',
              notificationText: 'Tap to return to your walk.',
              notificationChannelName: 'Walk recording',
              notificationIcon: AndroidResource(
                name: 'tamble_notification',
                defType: 'drawable',
              ),
              enableWakeLock: true,
              setOngoing: true,
            ),
          )
        : AppleSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 4,
            activityType: ActivityType.fitness,
            pauseLocationUpdatesAutomatically: false,
            showBackgroundLocationIndicator: true,
            allowBackgroundLocationUpdates: true,
          );
    void failed() {
      if (_closed || generation != _generation) return;
      unawaited(
        _serial(() async {
          if (generation != _generation) return;
          problem =
              'Location stopped. Your route is saved. Resume to continue.';
          await _pause();
        }),
      );
    }

    try {
      _positions = Geolocator.getPositionStream(locationSettings: settings)
          .listen(
            (p) {
              unawaited(
                _serial(() async {
                  if (!_closed && generation == _generation) await _fix(p);
                }).catchError((Object _) {
                  failed();
                }),
              );
            },
            onError: (Object _) => failed(),
            onDone: failed,
          );
    } catch (_) {
      await _pause();
      rethrow;
    }
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_closed || generation != _generation) return;
      _notify();
      if (now - (state['checkpoint'] as int) >= 10000) {
        unawaited(
          _serial(() async {
            if (!_closed && generation == _generation) {
              state['checkpoint'] = now;
              await _save();
            }
          }).catchError((Object _) {
            failed();
          }),
        );
      }
    });
    _notify();
  }

  Future<void> _fix(Position p) async {
    final stamp = p.timestamp.millisecondsSinceEpoch;
    if (!running ||
        stamp < (state['since'] as int) - 1000 ||
        (stamp - now).abs() > 30000 ||
        !p.accuracy.isFinite ||
        p.accuracy <= 0 ||
        p.accuracy > 35 ||
        !p.latitude.isFinite ||
        !p.longitude.isFinite) {
      return;
    }
    final prev = points.lastOrNull;
    if (prev != null && stamp <= prev.stamp) return;
    final altitude =
        p.altitudeAccuracy > 0 &&
            p.altitudeAccuracy <= 10 &&
            p.altitude.isFinite
        ? p.altitude
        : null;
    var leg = state['leg'] as int;
    double step = 0;
    if (prev != null && prev.leg == leg) {
      final seconds = (stamp - prev.stamp) / 1000;
      if (seconds > 120) {
        leg++;
        state['altAnchor'] = null;
        state['speed'] = null;
      } else {
        step = Geolocator.distanceBetween(
          prev.latitude,
          prev.longitude,
          p.latitude,
          p.longitude,
        );
        if (step < math.max(4, p.accuracy * .5) || step / seconds > 4.5) return;
        state['speed'] = step / seconds;
        state['speedAt'] = stamp;
      }
    }
    final fix = WalkFix(
      walkId: state['id'],
      stamp: stamp,
      leg: leg,
      latitude: p.latitude,
      longitude: p.longitude,
      altitude: altitude,
    );
    final anchor = state['altAnchor'] as double?;
    if (altitude != null && anchor != null) {
      final diff = altitude - anchor;
      state['ascent'] ??= 0.0;
      if (diff.abs() >= 3) {
        state['ascent'] = (state['ascent'] as num) + math.max(0, diff);
        state['altAnchor'] = altitude;
      }
    } else {
      state['altAnchor'] = altitude;
    }
    state.addAll({'meters': meters + step, 'leg': leg, 'checkpoint': now});
    await db.transaction(() async {
      await db.into(db.walkFixes).insert(fix);
      await _save();
    });
    points.add(fix);
    _notify();
  }

  Future<void> pause() => _serial(_pause);
  Future<void> _pause() async {
    if (!running) return;
    final elapsed = activeMs;
    _generation++;
    _clock?.cancel();
    await _positions?.cancel();
    _positions = null;
    state.addAll({
      'status': 'paused',
      'bank': elapsed,
      'speed': null,
      'checkpoint': now,
    });
    await _save();
    _notify();
  }

  Future<void> finish(double? kg) => _serial(() async {
    if (!hasWalk) return;
    await _pause();
    final start = at(state['start']), end = DateTime.now();
    final summary = {
      'start': start.toUtc().toIso8601String(),
      'end': end.toUtc().toIso8601String(),
      'meters': meters,
      'activeMs': activeMs,
      'ascent': state['ascent'],
      'kcal': kg != null && kg > 0 && meters > 0 ? kg * meters / 2000 : null,
      'shareSummary': false,
    };
    await db.transaction(() async {
      await db.saveWellness('walk', state['id'], dateKey(start), summary);
      await db.putHealthSetting('activeWalk', {});
    });
    state = {};
    points = [];
    problem = null;
    _notify();
  });
  @override
  void dispose() {
    _closed = true;
    _generation++;
    _clock?.cancel();
    unawaited(_positions?.cancel());
    super.dispose();
  }
}

List<List<num>> portableRoute(List<WalkFix> points) {
  if (points.isEmpty) return [];
  final length = math.min(3000, points.length);
  return List.generate(length, (i) {
    final p =
        points[length == 1
            ? 0
            : (i * (points.length - 1) / (length - 1)).round()];
    return [p.latitude, p.longitude, p.leg];
  });
}
