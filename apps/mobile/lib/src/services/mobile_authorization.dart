import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// One authorization-code transaction with the configured Keycloak realm.
class MobileAuthorization {
  MobileAuthorization(this.issuer, this.client, this.redirect, this.scopes) {
    if (issuer.scheme != 'https' &&
        !(issuer.scheme == 'http' &&
            const {'localhost', '127.0.0.1', '::1'}.contains(issuer.host))) {
      throw StateError('Sign-in requires a secure connection.');
    }
  }
  final Uri issuer, redirect;
  final String client;
  final List<String> scopes;
  final String verifier = _random(), state = _random(), nonce = _random();
  static String _encode(List<int> bytes) =>
      base64UrlEncode(bytes).replaceAll('=', '');
  static String _random() {
    final random = Random.secure();
    return _encode(List.generate(32, (_) => random.nextInt(256)));
  }

  Uri get start => Uri.parse('$issuer/protocol/openid-connect/auth').replace(
    queryParameters: {
      'client_id': client,
      'redirect_uri': redirect.toString(),
      'response_type': 'code',
      'scope': scopes.join(' '),
      'state': state,
      'nonce': nonce,
      'prompt': 'login',
      'code_challenge_method': 'S256',
      'code_challenge': _encode(sha256.convert(ascii.encode(verifier)).bytes),
    },
  );
  bool isRealmPage(Uri uri) =>
      uri.scheme == issuer.scheme &&
      uri.hasAuthority &&
      uri.userInfo.isEmpty &&
      uri.origin == issuer.origin &&
      (uri.path.startsWith('${issuer.path}/') ||
          uri.path.startsWith('/resources/'));
  bool isCallback(Uri uri) =>
      uri.scheme == redirect.scheme &&
      uri.hasAuthority == redirect.hasAuthority &&
      uri.authority == redirect.authority &&
      uri.path == redirect.path &&
      !uri.hasFragment;
  String codeFrom(Uri uri, {bool passwordChange = false}) {
    final params = uri.queryParametersAll;
    if (!isCallback(uri) ||
        params['state']?.length != 1 ||
        params['state']!.single != state ||
        params.containsKey('error') ||
        (passwordChange && params['kc_action_status']?.singleOrNull != 'success') ||
        params['code']?.length != 1 ||
        params['code']!.single.isEmpty ||
        (params.containsKey('iss') &&
            (params['iss']!.length != 1 ||
                params['iss']!.single != issuer.toString()))) {
      throw const FormatException(
        'Sign-in could not be verified. Please try again.',
      );
    }
    return params['code']!.single;
  }
}
