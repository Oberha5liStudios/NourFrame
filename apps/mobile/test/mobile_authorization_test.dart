import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthos/src/services/mobile_authorization.dart';

void main() {
  final issuer = Uri.parse('https://192.0.2.1/realms/healthos');
  final redirect = Uri.parse('com.healthos.app:/oauth2redirect');
  MobileAuthorization begin() =>
      MobileAuthorization(issuer, 'healthos-mobile', redirect, ['openid']);
  test(
    'makes a fresh S256 challenge and accepts only the matching callback',
    () {
      final tx = begin();
      expect(tx.state, isNot(begin().state));
      expect(
        tx.start.queryParameters['code_challenge'],
        base64UrlEncode(sha256.convert(ascii.encode(tx.verifier)).bytes)
            .replaceAll('=', ''),
      );
      expect(tx.start.queryParameters['nonce'], isNotEmpty);
      final ok = redirect.replace(
        queryParameters: {
          'code': 'fixture',
          'state': tx.state,
          'iss': issuer.toString(),
        },
      );
      expect(tx.codeFrom(ok), 'fixture');
      for (final bad in [
        ok.replace(path: '/different'),
        ok.replace(scheme: 'https'),
        ok.replace(query: 'state=wrong&code=fixture'),
        ok.replace(query: 'state=${tx.state}&code=a&code=b'),
        ok.replace(query: 'state=${tx.state}&code=a&iss=https://other.example'),
      ]) {
        expect(() => tx.codeFrom(bad), throwsFormatException);
      }
    },
  );
  test('confines sign-in to the configured secure realm and its resources', () {
    final tx = begin();
    expect(tx.isRealmPage(tx.start), isTrue);
    expect(
      tx.isRealmPage(issuer.resolve('/resources/assets/login.css')),
      isTrue,
    );
    for (final other in [
      'https://other.example/realms/healthos/login',
      'https://192.0.2.1/admin/',
      'http://192.0.2.1/realms/healthos/foo',
      'file:///resources/local',
      'javascript:alert(1)',
    ]) {
      expect(tx.isRealmPage(Uri.parse(other)), isFalse);
    }
    expect(
      () => MobileAuthorization(
        issuer.replace(scheme: 'http'),
        'mobile',
        redirect,
        [],
      ),
      throwsStateError,
    );
  });
}
