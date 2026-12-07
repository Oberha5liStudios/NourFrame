import 'dart:convert';

import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthos/src/services/auth_service.dart';

String fixtureAccess(String subject) {
  final claims = base64UrlEncode(
    utf8.encode(jsonEncode({'iss': AuthService.issuer, 'sub': subject})),
  );
  return 'fixture.$claims.fixture';
}

class FixtureIdentityProvider extends FlutterAppAuth {
  String returnedSubject = 'test-account';
  @override
  Future<TokenResponse> token(TokenRequest request) async {
    expect(request.refreshToken, 'synthetic-grant');
    return TokenResponse(
      fixtureAccess(returnedSubject),
      'synthetic-next',
      null,
      null,
      'Bearer',
      null,
      null,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storage = FlutterSecureStorage();
  late AuthService auth;
  late FixtureIdentityProvider identity;
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      AuthService.biometricSetting: 'yes',
      AuthService.biometricLastActive: DateTime.now().toUtc().toIso8601String(),
      'access_token': fixtureAccess('test-account'),
      'refresh_token': 'synthetic-grant',
    });
    identity = FixtureIdentityProvider();
    auth = AuthService(appAuth: identity);
  });

  test('sign-out clears the active session and fingerprint restores the enrolled account', () async {
    await auth.signOut(keepFingerprint: true);
    expect(await storage.read(key: AuthService.biometricLastActive), isNull);
    expect(await auth.restore(), isNull);
    expect(await storage.read(key: 'refresh_token'), isNull);
    expect(await auth.hasBiometricSignIn(), isTrue);
    await auth.signInWithFingerprint();
    expect((await auth.restore())?.refreshToken, 'synthetic-next');
    expect(await auth.hasBiometricSignIn(), isFalse);
    expect(await storage.read(key: AuthService.biometricSetting), 'yes');
  });

  test(
    'a different subject cannot open a session with the enrolled grant',
    () async {
      await auth.signOut(keepFingerprint: true);
      identity.returnedSubject = 'other-test-account';
      await expectLater(auth.signInWithFingerprint(), throwsStateError);
      expect(await auth.restore(), isNull);
      expect(await storage.read(key: 'refresh_token'), isNull);
      await auth.signOut();
      expect(await auth.hasBiometricSignIn(), isFalse);
      expect(await storage.read(key: AuthService.biometricSetting), isNull);
    },
  );
}
