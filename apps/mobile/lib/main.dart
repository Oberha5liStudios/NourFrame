import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'src/services/push_service.dart';
import 'src/app.dart';
import 'src/services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.initialize();
  if(Platform.isAndroid && pushAvailable)FirebaseMessaging.onBackgroundMessage(backgroundPlanUpdate);
  runApp(const ProviderScope(child: HealthOsApp()));
}

