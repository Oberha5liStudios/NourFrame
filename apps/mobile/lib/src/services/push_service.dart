import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../database/app_database.dart';
import '../providers.dart';
import 'api_service.dart';
import 'notification_service.dart';

const _apple = MethodChannel('nourframe/apns');
const _storage = FlutterSecureStorage();
const _options = FirebaseOptions(
  apiKey: String.fromEnvironment('FCM_API_KEY'),
  appId: String.fromEnvironment('FCM_APP_ID'),
  messagingSenderId: String.fromEnvironment('FCM_SENDER_ID'),
  projectId: String.fromEnvironment('FCM_PROJECT_ID'),
);
bool get pushAvailable =>
    Platform.isIOS ||
    (Platform.isAndroid &&
        _options.apiKey.isNotEmpty &&
        _options.appId.isNotEmpty &&
        _options.projectId.isNotEmpty &&
        _options.messagingSenderId.isNotEmpty);

@pragma('vm:entry-point')
Future<void> backgroundPlanUpdate(RemoteMessage message) async {
  if (message.data['type'] != 'plan_updated') return;
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  try {
    final session = await container.read(sessionProvider.future);
    if (session == null) return;
    final db = container.read(databaseProvider);
    if ((await db.planDoc('reminders'))?['push'] != true) return;
    final date = DateTime.tryParse(message.data['week'] ?? '');
    if (date == null) return;
    await ApiService(session).pullWeek(db, date);
    await NotificationService.instance.initialize();
    await NotificationService.instance.reconcile(db);
  } finally {
    container.dispose();
  }
}

class PlanPush {
  PlanPush(this.api, this.db, this.sync);
  final ApiService api;
  final AppDatabase db;
  final Future<void> Function(DateTime) sync;
  StreamSubscription<String>? tokens;
  StreamSubscription<RemoteMessage>? messages;
  bool disposed = false;
  Future<String> installation() async {
    final value = await _storage.read(key: 'push_installation');
    if (value != null) return value;
    final id = plannerId();
    await _storage.write(key: 'push_installation', value: id);
    return id;
  }

  Future<void> register(String token) async {
    if (disposed || (await db.planDoc('reminders'))?['push'] != true) return;
    await api.registerDevice(
      await installation(),
      Platform.isIOS ? 'ios' : 'android',
      token,
    );
  }

  Future<void> refresh() async {
    if (!pushAvailable || disposed) return;
    final preferences = await db.planDoc('reminders');
    if (preferences?['push'] != true) {
      if (preferences?['unregister'] == true) {
        await unregister();
        await db.putDoc('reminders', 'preferences', '', {
          ...preferences!,
          'unregister': false,
        });
      }
      return;
    }
    if (Platform.isIOS) {
      _apple.setMethodCallHandler((call) async {
        if (call.method == 'token') await register(call.arguments as String);
        if (call.method == 'week') {
          final day = DateTime.tryParse(call.arguments as String);
          if (day != null) await sync(day);
        }
      });
      final token = await _apple.invokeMethod<String>('register');
      if (token != null) await register(token);
    } else {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: _options);
      }
      messages ??= FirebaseMessaging.onMessage.listen((m) {
        final d = DateTime.tryParse(m.data['week'] ?? '');
        if (m.data['type'] == 'plan_updated' && d != null) {
          sync(d).catchError((Object _) {});
        }
      });
      tokens ??= FirebaseMessaging.instance.onRegistered.listen(
        (t) => register(t).catchError((Object _) {}),
      );
      await FirebaseMessaging.instance.register();
    }
  }

  Future<void> unregister() async {
    final id = await _storage.read(key: 'push_installation');
    if (id != null) await api.removeDevice(id);
  }

  void dispose() {
    disposed = true;
    tokens?.cancel();
    messages?.cancel();
    if (Platform.isIOS) _apple.setMethodCallHandler(null);
  }
}
