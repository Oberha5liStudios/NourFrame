import 'package:drift/drift.dart' hide Column, Table;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../database/app_database.dart';
import '../nutrition/food.dart';

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  String get localTimeZone => tz.local.name;
  void Function(String route)? onRoute;
  String? launchRoute;
  Future<void> _tail = Future.value();
  static const actions = {
    'eat': 'Mark as eaten',
    'snooze': 'In 15 min',
    'skip': 'Skip',
  };
  Future<void> initialize() async {
    tz.initializeTimeZones();
    await refreshZone();
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          notificationCategories: [
            DarwinNotificationCategory(
              'meal-reminder',
              actions: [
                for (final e in actions.entries)
                  DarwinNotificationAction.plain(
                    e.key,
                    e.value,
                    options: {
                      DarwinNotificationActionOption.foreground,
                      DarwinNotificationActionOption.authenticationRequired,
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
      onDidReceiveNotificationResponse: _response,
    );
    final info = await _plugin.getNotificationAppLaunchDetails();
    if (info?.didNotificationLaunchApp == true &&
        info?.notificationResponse != null) {
      _response(info!.notificationResponse!);
    }
  }

  Future<void> refreshZone() async {
    try {
      tz.setLocalLocation(
        tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier),
      );
    } catch (_) {}
  }

  void _response(NotificationResponse r) {
    try {
      final p = jsonDecode(r.payload ?? '') as Json;
      if (p['route'] is String) {
        final route = p['route'] as String;
        if (onRoute == null) {
          launchRoute = route;
        } else {
          onRoute!(route);
        }
        return;
      }
      final path = Uri(
        path: '/planner',
        queryParameters: {
          'meal': p['meal'],
          'action': r.actionId ?? 'view',
          'revision': '${p['revision']}',
          'tap': DateTime.now().microsecondsSinceEpoch.toString(),
        },
      ).toString();
      if (onRoute == null) {
        launchRoute = path;
      } else {
        onRoute!(path);
      }
    } on FormatException {
      /* Older reminders have a path payload. */
      final id = r.payload?.split('/').last;
      if (id != null) {
        final path = '/planner?meal=$id';
        if (onRoute == null) {
          launchRoute = path;
        } else {
          onRoute!(path);
        }
      }
    }
  }

  Future<bool> requestPermission() async {
    final android = await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    final ios = await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    return android ?? ios ?? false;
  }

  static int stableId(String id) {
    var hash = 0x811c9dc5;
    for (final c in id.codeUnits) {
      hash = ((hash ^ c) * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }

  Future<void> cancelMeal(String id) => _plugin.cancel(id: stableId(id));
  Future<void> clear() {
    final next = _tail.then((_) => _plugin.cancelAll());
    _tail = next.catchError((Object _) {});
    return next;
  }

  Future<void> snooze(AppDatabase db, LocalPlannedMeal meal) async {
    final pref = await db.planDoc('reminders');
    if (pref?['enabled'] != true) {
      throw StateError('Enable meal reminders first.');
    }
    await db.putDoc('snooze-${meal.id}', 'snooze', '', {
      'id': meal.id,
      'revision': meal.revision,
      'at': DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 15))
          .toIso8601String(),
    });
    await reconcile(db);
  }

  Future<void> reconcile(AppDatabase db) {
    final next = _tail.then((_) => _sync(db));
    _tail = next.catchError((Object _) {});
    return next;
  }

  Future<bool> requestPreciseAlarms() async =>
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestExactAlarmsPermission() ??
      false;

  Future<void> _sync(AppDatabase db) async {
    await refreshZone();
    final pref = await db.planDoc('reminders') ?? {};
    final pending = await _plugin.pendingNotificationRequests();
    final existing = {for (final p in pending) p.id: p.payload};
    final keep = <int>{}, validDelivered = <int>{};
    final exact =
        await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.canScheduleExactNotifications() ??
        false;
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    bool quiet(DateTime local) {
      if (pref['quiet'] != true) return false;
      final start = pref['startMinute'] ?? (pref['start'] ?? 22) * 60,
          end = pref['endMinute'] ?? (pref['end'] ?? 7) * 60,
          minute = local.hour * 60 + local.minute;
      return start < end
          ? minute >= start && minute < end
          : minute >= start || minute < end;
    }

    final reminders=(pref['routines'] as List? ?? []).cast<Json>().where((r)=>r['enabled']==true).take(12).toList();
    final schedules=await (db.select(db.wellnessEntries)..where((r)=>r.kind.equals('schedule'))).get();
    for(final s in schedules.where((r)=>r.document!=null)){
      final v=s.data;
      if(v['reminders']!=true || v['through']!=null)continue;
      for(final minute in (v['times'] as List).cast<int>()){
        reminders.add({'id':'supplement/${s.id}/$minute','name':v['name'],'hour':minute~/60,'minute':minute%60,'weekday':0,'route':'/health/routine','supplement':true});
      }
    }
    for(final r in reminders){
      final now = tz.TZDateTime.now(tz.local);
      var when = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        r['hour'],
        r['minute'],
      );
      while (!when.isAfter(now) ||
          (r['weekday'] != 0 && when.weekday != r['weekday'])) {
        when = tz.TZDateTime(
          tz.local,
          when.year,
          when.month,
          when.day + 1,
          r['hour'],
          r['minute'],
        );
      }
      if (r['supplement']!=true && quiet(when)) continue;
      final id = stableId(r['id']), hidden = pref['private'] != false;
      final payload = jsonEncode({
        'route': r['route'],
        'title': pref['private']==false ? r['name'] : null,
        'hour': r['hour'],
        'minute': r['minute'],
        'weekday': r['weekday'],
        'private': hidden,
        'zone': localTimeZone,
        'exact': exact,
      });
      keep.add(id);
      if (existing[id] == payload) continue;
      await _plugin.zonedSchedule(
        id: id,
        title: hidden ? 'NourFrame reminder' : r['name'],
        body: 'Open NourFrame',
        scheduledDate: when,
        matchDateTimeComponents: r['weekday'] == 0
            ? DateTimeComponents.time
            : DateTimeComponents.dayOfWeekAndTime,
        androidScheduleMode: mode,
        payload: payload,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'personal-reminders',
            'Personal reminders',
            visibility: NotificationVisibility.private,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    }
    if (pref['enabled'] == true) {
      final now = DateTime.now();
      final snoozes = await (db.select(
        db.plannerDocuments,
      )..where((r) => r.kind.equals('snooze'))).get();
      final overrides = <String, Json>{};
      for (final d in snoozes) {
        final s = jsonDecode(d.document);
        if (DateTime.parse(s['at'])
            .isAfter(now.subtract(const Duration(days: 1)))) {
          overrides[s['id']] = s;
        } else {
          await (db.delete(
            db.plannerDocuments,
          )..where((r) => r.id.equals(d.id))).go();
        }
      }
      final rows =
          await (db.select(db.localPlannedMeals)
                ..where(
                  (r) =>
                      r.published.equals(true) &
                      r.status.equals('planned') &
                      (r.scheduledAt.isBiggerThanValue(
                            now.toUtc().subtract(const Duration(days: 1)),
                          ) |
                          r.id.isIn(overrides.keys)),
                )
                ..orderBy([(r) => OrderingTerm.asc(r.scheduledAt)]))
              .get();
      final upcoming = <(LocalPlannedMeal, DateTime)>[];
      for (final m in rows) {
        final override = overrides[m.id];
        final scheduled = override?['revision'] == m.revision
            ? DateTime.parse(override!['at'])
            : m.scheduledAt;
        if (quiet(tz.TZDateTime.from(scheduled, tz.local))) continue;
        if (!scheduled.isAfter(now)) {
          final id = stableId(m.id);
          validDelivered.add(id);
          final raw = existing[id];
          if (raw != null && raw.startsWith('{')) {
            final p = jsonDecode(raw);
            // Android may batch an inexact alarm past its requested time.
            if (p['revision'] == m.revision &&
                p['private'] == (pref['private'] != false) &&
                p['at'] == scheduled.toUtc().millisecondsSinceEpoch) {
              keep.add(id);
            }
          }
          continue;
        }
        upcoming.add((m, scheduled));
      }
      upcoming.sort((a, b) => a.$2.compareTo(b.$2));
      for (final (m, scheduled) in upcoming.take(
        (60 - keep.length).clamp(0, 60),
      )) {
        final id = stableId(m.id), hidden = pref['private'] != false;
        final payload = jsonEncode({
          'meal': m.id,
          'revision': m.revision,
          'at': scheduled.toUtc().millisecondsSinceEpoch,
          'private': hidden,
          'nutrition': pref['nutrition'] != false,
          'zone': localTimeZone,
          'exact': exact,
        });
        keep.add(id);
        if (existing[id] == payload) continue;
        final n = jsonDecode(m.nutrientsJson);
        final preview = [
          if (n['caloriesKcal'] != null) '${fmt(n['caloriesKcal'])} kcal',
          if (n['proteinGrams'] != null) '${fmt(n['proteinGrams'])} g protein',
        ].join(' · ');
        await _plugin.zonedSchedule(
          id: id,
          title: hidden
              ? 'NourFrame meal reminder'
              : 'Time for ${m.category.replaceAll('_', ' ')} — ${m.name}',
          body: hidden
              ? 'Open your planner to view this meal.'
              : [
                  m.portionDescription,
                  if (pref['nutrition'] != false && preview.isNotEmpty) preview,
                ].join('\n'),
          scheduledDate: tz.TZDateTime.from(scheduled, tz.local),
          androidScheduleMode: mode,
          payload: payload,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              'meal-reminders',
              'Meal reminders',
              importance: Importance.high,
              priority: Priority.high,
              visibility: hidden
                  ? NotificationVisibility.private
                  : NotificationVisibility.public,
              actions: [
                for (final e in actions.entries)
                  AndroidNotificationAction(
                    e.key,
                    e.value,
                    showsUserInterface: true,
                  ),
              ],
            ),
            iOS: const DarwinNotificationDetails(
              categoryIdentifier: 'meal-reminder',
            ),
          ),
        );
      }
    }
    for (final active in await _plugin.getActiveNotifications()) {
      final id = active.id;
      if (id != null && active.channelId != 'geolocator_channel_01' && !validDelivered.contains(id) && !keep.contains(id)) {
        await _plugin.cancel(id: id);
      }
    }
    for (final old in pending) {
      if (!keep.contains(old.id)) await _plugin.cancel(id: old.id);
    }
  }
}
