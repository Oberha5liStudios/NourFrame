import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthos/src/account/device_lock.dart';
import 'package:healthos/src/services/auth_service.dart';

void main() {
  testWidgets(
    'quick switches and process restoration respect the same timeout',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({
        AuthService.biometricSetting: 'yes',
      });
      var now = DateTime.utc(2026, 1, 1);
      Future<void> launch(AuthService auth) async {
        await tester.pumpWidget(
          MaterialApp(
            home: DeviceLockGate(
              authService: auth,
              now: () => now,
              onSignOut: () async {},
              child: const Text('Diary'),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      void lifecycle(AppLifecycleState state) =>
          tester.binding.handleAppLifecycleStateChanged(state);
      await launch(AuthService()..justAuthenticated = true);
      expect(find.text('Diary'), findsOneWidget);
      lifecycle(AppLifecycleState.hidden);
      now = now.add(const Duration(minutes: 29));
      lifecycle(AppLifecycleState.paused);
      lifecycle(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('Diary'), findsOneWidget);

      lifecycle(AppLifecycleState.hidden);
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      now = now.add(const Duration(minutes: 5));
      lifecycle(AppLifecycleState.resumed);
      await launch(AuthService());
      expect(find.text('Diary'), findsOneWidget);

      lifecycle(AppLifecycleState.hidden);
      now = now.add(const Duration(minutes: 29));
      lifecycle(AppLifecycleState.paused);
      now = now.add(const Duration(minutes: 1));
      lifecycle(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('Tamble is locked'), findsOneWidget);
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await launch(AuthService());
      expect(find.text('Tamble is locked'), findsOneWidget);
    },
  );

  testWidgets(
    'restored biometric sessions without a saved time require unlock',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({
        AuthService.biometricSetting: 'yes',
      });
      await tester.pumpWidget(
        MaterialApp(
          home: DeviceLockGate(
            authService: AuthService(),
            onSignOut: () async {},
            child: const Text('Diary'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unlock with biometrics'), findsOneWidget);
      expect(find.text('Diary'), findsNothing);
    },
  );
}
