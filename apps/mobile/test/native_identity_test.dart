import 'package:flutter_test/flutter_test.dart';
import 'package:healthos/src/services/identity_flow.dart';
import 'package:healthos/src/services/mobile_authorization.dart';

void main() {
  final issuer = Uri.parse('https://identity.example.test/realms/healthos');
  final transaction = MobileAuthorization(
    issuer,
    'healthos-mobile',
    Uri.parse('com.healthos.app:/oauth2redirect'),
    ['openid'],
  );
  test(
    'renders only first-party password fields and registered account actions',
    () {
      const form = '''
      <form id="kc-form-login" method="post" action="/realms/healthos/login-actions/authenticate">
        <input name="username" type="text"><input name="password" type="password" value="unused">
        <input name="credentialId" type="hidden">
      </form><a href="/realms/healthos/login-actions/reset-credentials">Forgot password?</a>
      <a href="https://outside.example/login-actions/registration">External link</a>''';
      final page = IdentityPage.read(form, transaction.start, transaction);
      expect(page.fields.map((f) => f.name), ['username', 'password']);
      expect(page.fields.last.initial, isEmpty);
      expect(page.links.keys, ['Forgot password?']);
      expect(page.hidden.keys, ['credentialId']);
      for (final replacement in [
        'https://outside.example/login-actions/authenticate',
        '/admin/realms/healthos',
      ]) {
        expect(
          () => IdentityPage.read(
            form.replaceFirst(
              '/realms/healthos/login-actions/authenticate',
              replacement,
            ),
            transaction.start,
            transaction,
          ),
          throwsFormatException,
        );
      }
      expect(
        () => IdentityPage.read(
          form.replaceFirst('kc-form-login', 'unknown-required-action'),
          transaction.start,
          transaction,
        ),
        throwsFormatException,
      );
    },
  );
  test(
    'password update requires a successful action bound to this transaction',
    () {
      final redirect = transaction.redirect.replace(
        queryParameters: {
          'code': 'fixture',
          'state': transaction.state,
          'kc_action_status': 'cancelled',
        },
      );
      expect(
        () => transaction.codeFrom(redirect, passwordChange: true),
        throwsFormatException,
      );
      expect(
        transaction.codeFrom(
          redirect.replace(
            queryParameters: {
              ...redirect.queryParameters,
              'kc_action_status': 'success',
            },
          ),
          passwordChange: true,
        ),
        'fixture',
      );
    },
  );
}
