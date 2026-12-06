import 'dart:convert';
import 'dart:async';


import 'package:drift/drift.dart' show OrderingTerm;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'database/app_database.dart';
import 'wellness/walk.dart';
import 'services/auth_service.dart';
import 'services/push_service.dart';
import 'services/api_service.dart';
import 'services/notification_service.dart';

final authServiceProvider = Provider((ref) => AuthService());
final sessionProvider = FutureProvider<AuthSession?>(
  (ref) => ref.read(authServiceProvider).restore(),
);
// The hostname migration kept the realm and its subjects. Preserve its on-device
// database namespace, including pending offline writes, after a fresh sign-in.
String accountDatabaseFilename(String issuer, String subject) {
  final namespace = issuer == 'https://auth.nourframe.com/realms/healthos'
      ? 'https://146.190.140.70/realms/healthos'
      : issuer;
  final account = const Uuid().v5(Namespace.url.value, jsonEncode([namespace, subject]));
  return 'nutrition-$account.sqlite';
}

final databaseProvider = Provider<AppDatabase>((ref) {
  final token = ref.watch(sessionProvider).value?.accessToken;
  if (token == null) throw StateError('Sign in to open the diary.');
  String filename = 'healthos.sqlite';
  if (token != 'development-bypass') {
    final parts = token.split('.');
    final claims = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    if (claims['sub'] is! String || claims['iss'] is! String) {
      throw StateError('Missing account identity.');
    }
    filename = accountDatabaseFilename(claims['iss'] as String, claims['sub'] as String);
  }
  final db = AppDatabase(null, filename);
  ref.onDispose(db.close);
  return db;
});
final todayMealsProvider = StreamProvider(
  (ref) => ref.watch(databaseProvider).watchMealsForDay(DateTime.now()),
);
final progressWeightsProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.localWeighIns).watch();
});

final latestWeightProvider = StreamProvider(
  (ref) => ref.watch(databaseProvider).watchLatestWeight(),
);
final libraryProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.libraryItems).watch();
});
final targetsProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.dailyTargets).watchSingleOrNull();
});
final recentProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.localFoodLogs)
        ..orderBy([(r) => OrderingTerm.desc(r.consumedAt)])
        ..limit(60))
      .watch();
});
final diaryProvider = StreamProvider.family<List<LocalFoodLog>, DateTime>(
  (ref, day) => ref.watch(databaseProvider).diary(day),
);
final pendingProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.syncOutbox).watch().map((rows) => rows.length);
});
final eraseLocalAccountProvider=Provider<Future<void> Function()>((ref){
  final db=ref.watch(databaseProvider),auth=ref.watch(authServiceProvider);
  Future<void>? active;
  Future<void> erase()async{
    await ref.read(recorderProvider).pause();
    await db.removeLegacyReportPreviews();
    await auth.markErasure(db.filename);
    final cleanup=auth.closeLocalDatabase(db);
    ref.invalidate(sessionProvider);
    await cleanup;
  }
  return ()=>active??=erase().whenComplete(()=>active=null);
});
final apiProvider = Provider<ApiService>((ref){
  final session=ref.watch(sessionProvider).requireValue!;
  return ApiService(session,refresh:ref.read(authServiceProvider).refresh,onClosed:()async{
    if(ref.mounted && ref.read(sessionProvider).value==session)await ref.read(eraseLocalAccountProvider)();
  });
});
final visibleSyncDays = Provider((ref) => <DateTime>{});
final watchSyncDay = Provider.autoDispose.family<void, DateTime>((ref, day) {
  final days = ref.watch(visibleSyncDays);
  days.add(day);
  ref.onDispose(() => days.remove(day));
});

class SyncConflict extends Notifier<NutritionConflict?> {
  @override
  NutritionConflict? build() {
    ref.watch(sessionProvider);
    return null;
  }
  void update(NutritionConflict? conflict) => state = conflict;
}
final syncConflictProvider = NotifierProvider<SyncConflict, NutritionConflict?>(SyncConflict.new);

final nutritionSyncProvider = Provider((ref) {
  final db = ref.watch(databaseProvider);
  final api = ref.watch(apiProvider);
  final visible = ref.watch(visibleSyncDays);
  Future<void> tail = Future.value();
  return (DateTime day) {
    final selectedDays = visible.toList();
    final next = tail.then(
      (_) async {
        if (!ref.mounted) return;
        try {
          await api.syncNutrition(db, day, NotificationService.instance.localTimeZone, visibleDays: selectedDays);
          if (ref.mounted && ref.read(syncConflictProvider) != null) ref.read(syncConflictProvider.notifier).update(null);
        } on NutritionConflict catch (e) {
          if (ref.mounted) ref.read(syncConflictProvider.notifier).update(e);
          rethrow;
        }
      },
    );
    tail = next.catchError((Object _) {});
    return next;
  };
});

final planPushProvider = Provider((ref) {
  final push = PlanPush(
    ref.watch(apiProvider),
    ref.watch(databaseProvider),
    ref.watch(nutritionSyncProvider),
  );
  ref.onDispose(push.dispose);
  return push;
});
