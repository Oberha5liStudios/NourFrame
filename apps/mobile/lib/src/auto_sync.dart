import 'dart:async';

import 'package:material_ui/material_ui.dart' show DateUtils;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'health/controller.dart';
import 'providers.dart';
import 'services/foreground_sync.dart';
import 'services/notification_service.dart';
import 'wellness/sync.dart';

final foregroundSyncProvider = Provider.autoDispose<void>((ref) {
  final db = ref.watch(databaseProvider), api = ref.watch(apiProvider);
  final sync = ref.watch(nutritionSyncProvider),
      wellness = ref.watch(wellnessSyncProvider);
  final health = ref.watch(healthProvider), push = ref.watch(planPushProvider);
  final visible = ref.watch(visibleSyncDays);
  final nutritionRevision = SyncRevision(),
      wellnessRevision = SyncRevision(),
      trainingRevision = SyncRevision();
  DateTime? lastRegistration;
  bool active() =>
      ref.mounted &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  final loop = ForegroundSync(active, () async {
    final versions = await api.syncVersions();
    if (!active()) return;
    final now = DateTime.now();
    final queue = (ref.read(pendingProvider).value ?? 0) == 0
        ? <String>{}
        : (await db.select(db.syncOutbox).get())
              .map((r) => r.operation)
              .toSet();
    if (!active()) return;
    final dates = {...visible, DateUtils.dateOnly(now)}.toList()..sort();
    await Future.wait([
      nutritionRevision.refresh(
        '${versions['nutrition']}|${dates.join(',')}',
        () => sync(now),
        pending: queue.any((op) => op != 'wellness'),
      ),
      wellnessRevision.refresh(
        versions['wellness']!,
        wellness.run,
        pending: queue.contains('wellness'),
      ),
      trainingRevision.refresh(versions['training']!, health.loadHevy),
      if (lastRegistration == null ||
          now.difference(lastRegistration!) >= const Duration(minutes: 1))
        push.refresh().then((_) => lastRegistration = now),
    ]);
  });

  final lifecycle = AppLifecycleListener(onResume: loop.run);
  ref.listen(pendingProvider, (before, after) {
    if ((after.value ?? 0) > 0 && before?.value != after.value) {
      loop.localEdit();
    }
  });
  Timer? reminderTimer;
  void reconcile() {
    reminderTimer?.cancel();
    reminderTimer = Timer(const Duration(milliseconds: 250), () {
      NotificationService.instance.reconcile(db).catchError((Object _) {});
    });
  }

  final meals = db
      .select(db.localPlannedMeals)
      .watch()
      .listen((_) => reconcile());
  final schedules =
      (db.select(db.wellnessEntries)..where((r) => r.kind.equals('schedule')))
          .watch()
          .listen((_) => reconcile());
  ref.onDispose(() {
    loop.dispose();
    lifecycle.dispose();
    reminderTimer?.cancel();
    meals.cancel();
    schedules.cancel();
  });
});
