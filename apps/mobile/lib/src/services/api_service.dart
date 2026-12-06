import 'dart:convert';
import 'dart:io';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../nutrition/food.dart';
import 'auth_service.dart';

class NutritionConflict implements Exception {
  NutritionConflict(this.operation, this.foodId, this.remote);
  final String operation;
  final String? foodId;
  final Json remote;

  Future<void> resolve(AppDatabase db, {required bool keepLocal}) =>
      db.transaction(() async {
        final queued = await (db.select(
          db.syncOutbox,
        )..where((r) => r.operation.equals(operation))).get();
        for (final item in queued) {
          if (jsonDecode(item.payloadJson)['id'] == foodId) {
            await (db.delete(
              db.syncOutbox,
            )..where((r) => r.id.equals(item.id))).go();
          }
        }
        final rev = remote['revision'] as int;
        if (foodId == null) {
          final local = await db.select(db.dailyTargets).getSingle();
          await db
              .into(db.dailyTargets)
              .insertOnConflictUpdate(
                DailyTarget(
                  id: 1,
                  revision: rev,
                  document: jsonEncode(remote['targets']),
                ),
              );
          if (keepLocal) await db.saveTargets(jsonDecode(local.document), rev);
        } else {
          final local = await (db.select(
            db.libraryItems,
          )..where((r) => r.id.equals(foodId!))).getSingle();
          await db
              .into(db.libraryItems)
              .insertOnConflictUpdate(
                LibraryItem(
                  id: foodId!,
                  revision: rev,
                  document: jsonEncode(remote['food']),
                ),
              );
          if (keepLocal) {
            await db.saveFood(foodId!, jsonDecode(local.document), rev);
          }
        }
      });
}

class ApiService {
  static const publicBaseUrl=String.fromEnvironment('API_BASE_URL',defaultValue:'http://localhost:3000');
  ApiService(AuthSession session,{Future<void> Function()? onClosed, Future<String?> Function()? refresh})
    : _dio = Dio(
        BaseOptions(
          baseUrl: publicBaseUrl,
          headers: AuthService.developmentBypass
              ? null
              : {'Authorization': 'Bearer ${session.accessToken}'},
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 15),
        ),
      ){
    final url=Uri.parse(_dio.options.baseUrl);
    if(url.scheme!='https' && !{'localhost','127.0.0.1','::1'}.contains(url.host))throw StateError('Tamble requires HTTPS for a remote API.');
    Future<String?>? refreshing;
    _dio.interceptors.add(InterceptorsWrapper(onError:(error,handler) async{
      if(error.response?.statusCode==410 && error.response?.data is Map && error.response?.data['error']=='account_closed'){
        if(onClosed!=null)unawaited(onClosed().catchError((Object _){}));
      }else if(error.response?.statusCode==401 && refresh!=null && error.requestOptions.extra['retried']!=true){
        try{
          final token=await (refreshing??=refresh().whenComplete(()=>refreshing=null));
          if(token!=null){
            _dio.options.headers['Authorization']='Bearer $token';
            final req=error.requestOptions;
            req.headers['Authorization']='Bearer $token';
            req.extra['retried']=true;
            return handler.resolve(await _dio.fetch(req));
          }
        }catch(_){}
      }
      handler.next(error);
    }));
  }

  final Dio _dio;
  // The account API derives user identity from the signed mobile access token.
  Future<dynamic> identityAccount({String method='GET', List<String> path=const [], Json? data}) async {
    final issuer = Uri.parse(AuthService.issuer);
    if(issuer.scheme!='https' && !['localhost','127.0.0.1','::1'].contains(issuer.host)) throw StateError('Invalid issuer');
    final uri = issuer.replace(pathSegments:[...issuer.pathSegments, 'account', ...path], query:null,fragment:null);
    final response = await _dio.requestUri<dynamic>(uri, data:data,
      options:Options(method:method,followRedirects:false,headers:{'Accept':'application/json'}));
    return response.data;
  }
  Future<Json> accountStatus() async=>(await _dio.get<Json>('/v1/account')).data!;
  Future<void> setAssistantAccess(bool enabled)=>_dio.put('/v1/account/assistant',data:{'enabled':enabled});
  Future<void> deleteAccount()=>_dio.delete('/v1/account',data:{'confirmation':'DELETE'});
  Future<void> exportServer(File target) async{
    await _dio.download('/v1/account/export',target.path,options:Options(receiveTimeout:const Duration(minutes:3)));
    final file=await target.open();
    try{
      const footer='{"complete":true}\n';
      final size=await file.length();
      if(size<footer.length)throw StateError('Incomplete export');
      await file.setPosition(size-footer.length);
      if(utf8.decode(await file.read(footer.length))!=footer)throw StateError('Incomplete export');
    }finally{await file.close();}
  }

  Future<Json> activityRequest(String path, {String method = 'GET', Json? body}) async {
    final url = Uri.parse(_dio.options.baseUrl);
    if (url.scheme != 'https' && !{'localhost', '127.0.0.1', '::1'}.contains(url.host)) {
      throw StateError('Use HTTPS or a localhost USB connection for health sync.');
    }
    final response = await _dio.request<Json>(
      '/v1/activity/$path',
      data: body,
      options: Options(
        method: method,
        receiveTimeout: path == 'hevy/sync' ? const Duration(minutes: 10) : null,
      ),
    );
    return response.data!;
  }
  Future<Json> lookup(String term, {bool barcode = false}) async {
    final response = await _dio.get<Json>(
      barcode ? '/v1/nutrition/barcode/$term' : '/v1/nutrition/search',
      queryParameters: barcode ? null : {'query': term},
    );
    return response.data!;
  }

  Future<Map<String, String>> syncVersions() async {
    try {
      final result = (await _dio.get<Json>('/v1/account/sync-versions')).data!;
      return {for (final key in ['nutrition', 'wellness', 'training']) key: result[key] as String};
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) rethrow;
      // A phone can update before its server. Keep the previous minute-based refresh.
      final minute = (DateTime.now().millisecondsSinceEpoch ~/ 60000).toString();
      return {'nutrition': minute, 'wellness': minute, 'training': minute};
    }
  }

  Future<void> syncNutrition(AppDatabase db, DateTime date, String zone, {List<DateTime> visibleDays = const []}) async {
    final queued = await (db.select(
      db.syncOutbox,
    )..orderBy([(r) => OrderingTerm.asc(r.rowId)])).get();
    final waitingFiles = <String>{};
    final changedDiaryDays = <DateTime>{};
    for (final item in queued) {
      var data = jsonDecode(item.payloadJson) as Json;
      Json? planned;
      String? voided;
      try {
        switch (item.operation) {
          case 'progressFile':
            final file = await (db.select(
              db.progressFiles,
            )..where((r) => r.id.equals(data['id']))).getSingle();
            await _dio.put(
              '/v1/progress/files/${data['id']}',
              queryParameters: {'kind': data['kind'], 'date': data['date']},
              data: Stream.value(file.bytes),
              options: Options(
                contentType: 'application/octet-stream',
                headers: {'content-length': file.bytes.length},
              ),
            );
          case 'progress':
            if (waitingFiles.contains(data['input']?['value']?['reportId'])) {
              continue;
            }
            await progress(data['action'], data['input']);
          case 'library':
          case 'diary':
            await _dio.post('/v1/nutrition/${item.operation}', data: data);
          case 'correctDiary':
            // An earlier planned-consumption acknowledgement can assign the canonical log ID.
            final latest = await (db.select(db.syncOutbox)..where((r) => r.id.equals(item.id))).getSingle();
            data = jsonDecode(latest.payloadJson) as Json;
            changedDiaryDays.add(DateTime.parse(data['originalDay']));
            if (data['replacement'] != null) {
              changedDiaryDays.add(DateTime.parse(data['replacement']['consumedAt']).toLocal());
            }
            await _dio.post('/v1/nutrition/diary/correct', data: {
              'id': data['id'], 'mutationId': data['mutationId'], 'replacement': data['replacement'],
            });
          case 'targets':
            await _dio.put('/v1/nutrition/targets', data: data);
          case 'createPlan':
            await _dio.post('/v1/meal-plans', data: data);
          case 'planner':
            final response = await planner(data['action'], data['input']);
            voided = response['voidedLogId'];
          case 'consumePlannedMeal':
            final result = await _dio.post<Json>(
              '/v1/planned-meals/${data['plannedMealId']}/consume',
              data: data,
            );
            planned = result.data!['log'] as Json;
          case 'logWeighIn':
            await _dio.post('/v1/weigh-ins', data: data);
          default:
            continue;
        }
      } on DioException catch (e) {
        final response = e.response?.data;
        if (item.operation == 'correctDiary' && response is Map &&
            ['CONFLICT', 'NOT_FOUND'].contains(response['error'])) {
          await db.transaction(() async {
            await (db.delete(db.localFoodLogs)..where((r) => r.id.equals(item.id))).go();
            await db.putDoc('diary-conflict-${item.id}', 'diaryConflict', data['originalDay'], {});
            await (db.delete(db.syncOutbox)..where((r) => r.id.equals(item.id))).go();
          });
          continue;
        }
        if (item.operation == 'progressFile' && e.response?.statusCode == 503) {
          waitingFiles.add(data['id']);
          continue;
        }
        if (['progress', 'progressFile'].contains(item.operation) &&
            [400, 403, 404, 409, 413, 415].contains(e.response?.statusCode)) {
          await db.transaction(() async {
            await db.putProgress(
              'conflict-${item.id}',
              'conflict',
              plannerDate(DateTime.now()),
              1,
              {
                'request': data,
                'message': e.response?.data is Map
                    ? e.response?.data['message'] ?? 'Change rejected'
                    : 'Change rejected',
              },
            );
            await (db.delete(
              db.syncOutbox,
            )..where((r) => r.id.equals(item.id))).go();
          });
          continue;
        }
        if ([400, 404, 409].contains(e.response?.statusCode) &&
            [
              'planner',
              'createPlan',
              'consumePlannedMeal',
            ].contains(item.operation)) {
          await db.transaction(() async {
            final id =
                data['input']?['id'] ?? data['id'] ?? data['plannedMealId'];
            final meal = id == null
                ? null
                : await (db.select(
                    db.localPlannedMeals,
                  )..where((r) => r.id.equals(id))).getSingleOrNull();
            final doc = await db.planDoc(meal?.mealPlanId ?? id ?? '');
            final week =
                doc?['weekStartsOn'] ??
                data['weekStartsOn'] ??
                plannerDate(plannerMonday(date));
            await db.putDoc('conflict-${item.id}', 'conflict', week, {
              'operation': data['action'] ?? item.operation,
              'request': data,
              'message':
                  'This change could not be applied to the server version.',
            });
            if (item.operation == 'consumePlannedMeal') {
              await (db.delete(
                db.localFoodLogs,
              )..where((r) => r.id.equals(data['idempotencyKey']))).go();
            }
            await (db.delete(
              db.syncOutbox,
            )..where((r) => r.id.equals(item.id))).go();
          });
          continue;
        }
        if (e.response?.statusCode == 409 &&
            (item.operation == 'targets' || item.operation == 'library')) {
          final route = item.operation == 'targets'
              ? 'targets'
              : 'library/${data['id']}';
          final remote = (await _dio.get<Json>('/v1/nutrition/$route')).data!;
          throw NutritionConflict(
            item.operation,
            data['id'] as String?,
            remote,
          );
        }
        rethrow;
      }
      await db.transaction(() async {
        if (voided != null) {
          await (db.delete(
            db.localFoodLogs,
          )..where((r) => r.id.equals(voided!))).go();
        }
        if (planned != null) {
          final removed = await (db.delete(db.localFoodLogs)
            ..where((e) => e.id.equals(data['idempotencyKey']))).go();
          final corrections = await (db.select(db.syncOutbox)
            ..where((r) => r.operation.equals('correctDiary'))).get();
          for (final correction in corrections) {
            final payload = jsonDecode(correction.payloadJson) as Json;
            if (payload['id'] == data['idempotencyKey']) {
              payload['id'] = planned!['id'];
              await (db.update(db.syncOutbox)..where((r) => r.id.equals(correction.id)))
                  .write(SyncOutboxCompanion(payloadJson: Value(jsonEncode(payload))));
            }
          }
          if (removed != 0) await _cacheEntry(db, planned!);
          await (db.update(db.localPlannedMeals)..where(
                (e) =>
                    e.id.equals(data['plannedMealId']) &
                    e.revision.equals((data['revision'] as int) + 1),
              ))
              .write(
                const LocalPlannedMealsCompanion(status: Value('consumed')),
              );
        }
        await (db.delete(
          db.syncOutbox,
        )..where((r) => r.id.equals(item.id))).go();
      });
    }
    final conflicts = await (db.select(
      db.plannerDocuments,
    )..where((r) => r.kind.equals('conflict'))).get();
    for (final w in conflicts.map((r) => r.week).toSet()) {
      if (w != plannerDate(plannerMonday(date))) {
        await pullWeek(db, DateTime.parse(w));
      }
    }
    final days = {for (final d in [date, ...visibleDays, ...changedDiaryDays]) DateTime(d.year, d.month, d.day)};
    final weeks = {for (final day in days) plannerMonday(day), plannerMonday(DateTime(date.year, date.month, date.day + 7))};
    for (final week in weeks) {
      await pullWeek(db, week);
    }
    String? cursor;
    do {
      final page = (await _dio.get<Json>(
        '/v1/nutrition/library',
        queryParameters: {'after': ?cursor},
      )).data!;
      await db.transaction(() async {
        final pending =
            (await (db.select(
                  db.syncOutbox,
                )..where((e) => e.operation.equals('library'))).get())
                .map((r) => jsonDecode(r.payloadJson)['id'])
                .toSet();
        for (final food in (page['foods'] as List).cast<Json>()) {
          if (pending.contains(food['id'])) continue;
          final cached = await (db.select(
            db.libraryItems,
          )..where((r) => r.id.equals(food['id']))).getSingleOrNull();
          if (cached == null || cached.revision < food['revision']) {
            await db
                .into(db.libraryItems)
                .insertOnConflictUpdate(
                  LibraryItem(
                    id: food['id'],
                    revision: food['revision'],
                    document: jsonEncode(food['food']),
                  ),
                );
          }
        }
      });
      cursor = page['next'] as String?;
    } while (cursor != null);
    for (final day in days) {
      await _pullDiaryDay(db, day, zone);
    }
    final now = DateTime.now();
    final snapshot = await progress('get_progress_summary', {
      'date': plannerDate(now),
      'timeZone': zone,
      'days': 366,
    });
    await db.mergeProgress(snapshot);
  }

  Future<void> _pullDiaryDay(AppDatabase db, DateTime date, String zone) async {
    final day = (await _dio.get<Json>(
      '/v1/nutrition/day',
      queryParameters: {
        'date': date.toIso8601String().split('T').first,
        'timeZone': zone,
      },
    )).data!;
    await db.transaction(() async {
      await db.mergeDailyTargets(day);
      await (db.delete(db.localFoodLogs)..where(
            (r) => r.id.isIn((day['voidedIds'] as List? ?? []).cast<String>()),
          ))
          .go();
      final corrections = await (db.select(db.syncOutbox)
        ..where((r) => r.operation.equals('correctDiary'))).get();
      final hidden = {for (final row in corrections) jsonDecode(row.payloadJson)['id']};
      for (final entry in (day['entries'] as List).cast<Json>()) {
        if (!hidden.contains(entry['id'])) await _cacheEntry(db, entry);
      }
    });
  }

  Future<Json> progress(String action, Json input) async =>
      (await _dio.post<Json>('/v1/progress/$action', data: input)).data!;
  Future<Uint8List> progressFile(AppDatabase db, String id) async {
    final local = await (db.select(
      db.progressFiles,
    )..where((r) => r.id.equals(id))).getSingleOrNull();
    if (local != null) return local.bytes;
    final response = await _dio.get<List<int>>(
      '/v1/progress/files/$id',
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = Uint8List.fromList(response.data!);
    await db
        .into(db.progressFiles)
        .insertOnConflictUpdate(ProgressFile(id: id, bytes: bytes));
    return bytes;
  }

  Future<void> registerDevice(
    String installation,
    String platform,
    String token,
  ) async {
    await _dio.put(
      '/v1/planner/device',
      data: {
        'installation': installation,
        'platform': platform,
        'token': token,
      },
    );
  }

  Future<void> removeDevice(String installation) async {
    await _dio.delete('/v1/planner/device/$installation');
  }

  Future<Json> planner(String action, Json input) async =>
      (await _dio.post<Json>('/v1/planner/$action', data: input)).data!;
  Future<void> pullWeek(AppDatabase db, DateTime date) async {
    final week = plannerDate(plannerMonday(date));
    final snapshot = await planner('get_weekly_meal_plan', {
      'weekStartsOn': week,
    });
    await db.cacheWeek(week, snapshot);
  }

  Future<void> _cacheEntry(AppDatabase db, Json entry) async {
    await db
        .into(db.localFoodLogs)
        .insertOnConflictUpdate(
          LocalFoodLog(
            id: entry['id'],
            plannedMealId: entry['plannedMealId'],
            consumedAt: DateTime.parse(entry['consumedAt']).toUtc(),
            nameSnapshot: entry['nameSnapshot'],
            portionSnapshot: entry['portionSnapshot'],
            servings: (entry['servings'] as num).toDouble(),
            nutrientsSnapshotJson: jsonEncode(entry['nutrientsSnapshot']),
            note: entry['note'],
            sourceJson: entry['sourceSnapshot'] == null
                ? null
                : jsonEncode(entry['sourceSnapshot']),
          ),
        );
  }

  Future<List<LocalPlannedMealsCompanion>> fetchDay(
    DateTime date,
    String timeZone,
  ) async {
    final localDate =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/meal-plans/day',
      queryParameters: {'date': localDate, 'timeZone': timeZone},
    );
    final meals = response.data?['meals'] as List<dynamic>? ?? const [];
    return meals.map((raw) {
      final meal = raw as Map<String, dynamic>;
      return LocalPlannedMealsCompanion.insert(
        id: meal['id'] as String,
        mealPlanId: meal['mealPlanId'] as String,
        scheduledAt: DateTime.parse(meal['scheduledAt'] as String).toUtc(),
        timeZone: meal['timeZone'] as String,
        category: meal['category'] as String,
        name: meal['name'] as String,
        portionDescription: meal['portionDescription'] as String,
        nutrientsJson: jsonEncode(meal['nutrients']),
        status: Value(meal['status'] as String),
        revision: Value(meal['revision'] as int),
      );
    }).toList();
  }
}
