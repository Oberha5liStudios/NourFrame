import 'dart:convert';

import '../database/app_database.dart' show eraseAccountFiles, AppDatabase;

import 'notification_service.dart';
import 'mobile_authorization.dart';

import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthSession {
  const AuthSession({
    required this.accessToken,
    this.refreshToken,
    this.expiresAt,
  });
  final String accessToken;
  final String? refreshToken;
  final DateTime? expiresAt;
}

class AuthService {
  AuthService({FlutterAppAuth? appAuth, FlutterSecureStorage? storage})
    : _appAuth = appAuth ?? const FlutterAppAuth(),
      _storage = storage ?? const FlutterSecureStorage();

  static const issuer = String.fromEnvironment(
    'KEYCLOAK_ISSUER',
    defaultValue: 'http://localhost:8080/realms/healthos',
  );
  static const clientId = 'healthos-mobile';
  static const redirectUrl = 'com.healthos.app:/oauth2redirect';
  static const developmentBypass = bool.fromEnvironment(
    'AUTH_DEV_BYPASS',
    defaultValue: false,
  );

  static const biometricSetting = 'device_biometric_lock';
  static const _owner = 'biometric_account';
  static const _savedGrant = 'fingerprint_sign_in';
  static const _vault = FlutterSecureStorage(
    aOptions: AndroidOptions.biometric(
      storageNamespace: 'nourframe_fingerprint',
      enforceBiometrics: true,
      requireBiometricsPerOperation: true,
      resetOnError: false,
      biometricType: AndroidBiometricType.strongBiometricOnly,
      biometricPromptTitle: 'Fingerprint sign-in for NourFrame',
      biometricPromptSubtitle:
          'Confirm to use your saved sign-in on this phone.',
      biometricPromptNegativeButton: 'Cancel',
    ),
  );

  final FlutterAppAuth _appAuth;
  final FlutterSecureStorage _storage;

  Future<void> _tokenWrites = Future.value();
  Future<T> _serialize<T>(Future<T> Function() work) {
    final next = _tokenWrites.then((_) => work());
    _tokenWrites = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  bool justAuthenticated = false;
  Future<void>? _closing;
  Future<void> closeLocalDatabase(AppDatabase db) {
    Future<void> close() async {
      await db.close();
      await finishErasure(db.filename);
    }

    return _closing ??= close().whenComplete(() => _closing = null);
  }

  Future<AuthSession?> restore() async {
    if (_closing != null) {
      await _closing;
      return null;
    }
    final pending = await _storage.read(key: 'pending_account_erase');
    if (pending != null) {
      await finishErasure(pending);
      return null;
    }
    if (developmentBypass) {
      if (await _storage.read(key: 'preview_closed') == 'yes') return null;
      return const AuthSession(accessToken: 'development-bypass');
    }
    var accessToken = await _storage.read(key: 'access_token');
    if (accessToken == null) return null;
    if (!_hasAccount(accessToken)) {
      try {
        accessToken = await refresh();
      } catch (_) {
        accessToken = null;
      }
      if (accessToken == null || !_hasAccount(accessToken)) {
        await signOut();
        return null;
      }
    }
    return AuthSession(
      accessToken: accessToken,
      refreshToken: await _storage.read(key: 'refresh_token'),
      expiresAt: DateTime.tryParse(
        await _storage.read(key: 'expires_at') ?? '',
      ),
    );
  }

  static bool _hasAccount(String token) => _subject(token) != null;

  static String? _subject(String token) {
    try {
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))),
      );
      final subject = claims['sub'];
      return claims['iss'] == issuer && subject is String && subject.isNotEmpty
          ? subject
          : null;
    } catch (_) {
      return null;
    }
  }

  Future<AuthSession?> signIn({
    Future<String?> Function(MobileAuthorization)? inApp,
  }) async {
    const scopes = [
      'openid',
      'profile',
      'offline_access',
      'health:read',
      'health:write',
      'plans:read',
      'plans:write',
    ];
    final TokenResponse response;
    if (inApp != null) {
      final transaction = MobileAuthorization(
        Uri.parse(issuer),
        clientId,
        Uri.parse(redirectUrl),
        scopes,
      );
      final code = await inApp(transaction);
      if (code == null) return null;
      response = await _appAuth.token(
        TokenRequest(
          clientId,
          redirectUrl,
          issuer: issuer,
          authorizationCode: code,
          codeVerifier: transaction.verifier,
          nonce: transaction.nonce,
          allowInsecureConnections: _loopback(issuer),
        ),
      );
    } else {
      response = await _appAuth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          clientId,
          redirectUrl,
          issuer: issuer,
          scopes: scopes,
          promptValues: const ['login'],
          allowInsecureConnections: _loopback(issuer),
        ),
      );
    }
    return _serialize(() async {
      final previous = await _storage.read(key: _owner);
      final subject = _subject(response.accessToken ?? '');
      if (subject == null) throw StateError('Missing account identity.');
      if (previous != null && previous != jsonEncode([issuer, subject])) {
        await _storage.delete(key: biometricSetting);
      }
      await _forgetGrant();
      return _storeSession(response);
    });
  }

  Future<AuthSession> _storeSession(
    TokenResponse response, {
    String? previousRefresh,
  }) async {
    final accessToken = response.accessToken;
    if (accessToken == null || !_hasAccount(accessToken)) {
      throw StateError(
        'The sign-in service did not return an account identity. Check the realm configuration.',
      );
    }
    final refresh = response.refreshToken ?? previousRefresh;
    await _storage.write(key: 'refresh_token', value: refresh);
    await _storage.write(
      key: 'expires_at',
      value: response.accessTokenExpirationDateTime?.toUtc().toIso8601String(),
    );
    await _storage.write(key: 'access_token', value: accessToken);
    return AuthSession(
      accessToken: accessToken,
      refreshToken: refresh,
      expiresAt: response.accessTokenExpirationDateTime,
    );
  }

  Future<void> markErasure(String filename) =>
      _storage.write(key: 'pending_account_erase', value: filename);
  Future<void> finishErasure(String filename) async {
    await eraseAccountFiles(filename);
    await NotificationService.instance.clear();
    await signOut();
    if (developmentBypass) {
      await _storage.write(key: 'preview_closed', value: 'yes');
    }
    await _storage.delete(key: 'pending_account_erase');
  }

  Future<String?> refresh() => _serialize(_refresh);

  Future<String?> _refresh() async {
    final token = await _storage.read(key: 'refresh_token');
    if (token == null) return null;
    final next = await _appAuth.token(
      TokenRequest(
        clientId,
        redirectUrl,
        issuer: issuer,
        refreshToken: token,
        allowInsecureConnections: _loopback(issuer),
      ),
    );
    if (next.accessToken == null ||
        token != await _storage.read(key: 'refresh_token')) {
      return null;
    }
    await _storage.write(key: 'access_token', value: next.accessToken);
    await _storage.write(
      key: 'refresh_token',
      value: next.refreshToken ?? token,
    );
    await _storage.write(
      key: 'expires_at',
      value: next.accessTokenExpirationDateTime?.toUtc().toIso8601String(),
    );
    return next.accessToken;
  }

  static bool _loopback(String uri) =>
      {'127.0.0.1', 'localhost', '::1'}.contains(Uri.parse(uri).host);

  Future<bool> hasBiometricSignIn() async =>
      await _storage.read(key: biometricSetting) == 'yes' &&
      await _storage.read(key: _owner) != null &&
      await _vault.containsKey(key: _savedGrant);

  Future<void> _forgetGrant() async {
    if (await _storage.read(key: _owner) != null) {
      await _vault.delete(key: _savedGrant);
      await _storage.delete(key: _owner);
    }
  }

  Future<void> signInWithFingerprint() => _serialize(() async {
    if (!await hasBiometricSignIn()) throw StateError('Use account sign-in.');
    final owner = await _storage.read(key: _owner);
    final token = await _vault.read(key: _savedGrant);
    if (token == null) throw StateError('Use account sign-in.');
    final response = await _appAuth.token(
      TokenRequest(
        clientId,
        redirectUrl,
        issuer: issuer,
        refreshToken: token,
        allowInsecureConnections: _loopback(issuer),
      ),
    );
    final subject = _subject(response.accessToken ?? '');
    if (subject == null || owner != jsonEncode([issuer, subject])) {
      throw StateError('Use account sign-in.');
    }
    await _storeSession(response, previousRefresh: token);
    await _forgetGrant();
    justAuthenticated = true;
  });

  Future<void> signOut({bool keepFingerprint = false}) => _serialize(() async {
    justAuthenticated = false;
    try {
      await _forgetGrant();
      if (keepFingerprint &&
          await _storage.read(key: biometricSetting) == 'yes') {
        final token = await _storage.read(key: 'refresh_token');
        final subject = _subject(
          await _storage.read(key: 'access_token') ?? '',
        );
        if (token != null && subject != null) {
          await _storage.write(
            key: _owner,
            value: jsonEncode([issuer, subject]),
          );
          // A canceled save still signs out. Password sign-in remains available.
          try {
            await _vault.write(key: _savedGrant, value: token);
          } on Exception {
            await _vault.delete(key: _savedGrant);
          }
        }
      } else if (!keepFingerprint) {
        await _storage.delete(key: biometricSetting);
      }
    } finally {
      await _storage.delete(key: 'access_token');
      await _storage.delete(key: 'refresh_token');
      await _storage.delete(key: 'expires_at');
    }
  });
}
