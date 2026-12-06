// Native controls for the first-party Keycloak forms used by the pinned realm.
// Form actions and cookies belong to one authorization-code/PKCE transaction.
import 'dart:convert';
import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' show parse;

import 'mobile_authorization.dart';

class IdentityField {
  IdentityField(this.name, this.label, this.type, this.initial, this.autofill);
  final String name, label, type, initial, autofill;
}

class IdentityPage {
  IdentityPage(
    this.title,
    this.fields,
    this.hidden,
    this.action,
    this.links,
    this.message,
    this.logoutOtherSessions,
  );
  final String title, message;
  final bool? logoutOtherSessions;
  final List<IdentityField> fields;
  final Map<String, String> hidden;
  final Uri? action;
  final Map<String, Uri> links;

  factory IdentityPage.read(
    String markup,
    Uri uri,
    MobileAuthorization transaction,
  ) {
    final document = parse(markup);
    final form = document.querySelector('form');
    const titles = {
      'kc-form-login': 'Sign in',
      'kc-register-form': 'Create account',
      'kc-reset-password-form': 'Reset password',
      'kc-passwd-update-form': 'Set a new password',
      'kc-update-profile-form': 'Account details',
      'kc-update-email-form': 'Update email',
      'kc-otp-login-form': 'Verification code',
    };
    final title = titles[form?.id];
    Uri checked(String value) {
      final target = uri.resolve(value);
      if (!transaction.isRealmPage(target) ||
          !target.path.startsWith(
            '${transaction.issuer.path}/login-actions/',
          )) {
        throw const FormatException('Unexpected sign-in destination.');
      }
      return target;
    }

    Uri? action;
    bool? logoutOtherSessions;
    final fields = <IdentityField>[], hidden = <String, String>{};
    if (form != null) {
      if (title == null ||
          form.attributes['method']?.toLowerCase() != 'post' ||
          form.attributes['action'] == null) {
        throw const FormatException('Unsupported identity challenge.');
      }
      action = checked(form.attributes['action']!);
      for (final input in form.querySelectorAll(
        'input[name], select[name], textarea[name]',
      )) {
        final name = input.attributes['name']!,
            type = input.attributes['type'] ?? 'text';
        if (input.attributes.containsKey('disabled') ||
            ['submit', 'button'].contains(type)) {
          continue;
        }
        if (type == 'hidden' || input.attributes.containsKey('readonly')) {
          hidden[name] = input.attributes['value'] ?? '';
          continue;
        }
        if (type == 'checkbox' && name == 'logout-sessions') {
          logoutOtherSessions = input.attributes.containsKey('checked');
          continue;
        }
        if (type == 'checkbox' && name == 'rememberMe') {
          if (input.attributes.containsKey('checked')) {
            hidden[name] = input.attributes['value'] ?? 'on';
          }
          continue;
        }
        if (type == 'radio' && name == 'selectedCredentialId') {
          if (input.attributes.containsKey('checked')) {
            hidden[name] = input.attributes['value'] ?? '';
          }
          continue;
        }
        if (input.localName != 'input' ||
            !['text', 'password', 'email', 'tel', 'number'].contains(type)) {
          throw const FormatException('Unsupported account field.');
        }
        final label = document
            .querySelectorAll('label')
            .where((l) => l.attributes['for'] == input.id)
            .firstOrNull;
        fields.add(
          IdentityField(
            name,
            name == 'username' && title == 'Sign in'
                ? 'Email or username'
                : (label?.text.trim().replaceAll(RegExp(r'\s+'), ' ') ?? name),
            type,
            type == 'password' ? '' : input.attributes['value'] ?? '',
            input.attributes['autocomplete'] ?? '',
          ),
        );
      }
    }
    final links = <String, Uri>{};
    for (final link in document.querySelectorAll('a[href]')) {
      final href = link.attributes['href']!;
      final target = uri.resolve(href);
      if (!transaction.isRealmPage(target)) continue;
      final path = target.path;
      if (path == '${transaction.issuer.path}/login-actions/registration') {
        links['Create account'] = checked(href);
      }
      if (path ==
          '${transaction.issuer.path}/login-actions/reset-credentials') {
        links['Forgot password?'] = checked(href);
      }
    }
    final messages = document
        .querySelectorAll(
          '.kc-feedback-text, #input-error, [role="alert"], .pf-v5-c-alert__title, .instruction',
        )
        .map((Element e) => e.text.trim().replaceAll(RegExp(r'\s+'), ' '))
        .where((s) => s.isNotEmpty)
        .toSet();
    return IdentityPage(
      title ?? 'Account sign-in',
      fields,
      hidden,
      action,
      links,
      messages.isEmpty && form == null
          ? (document.querySelector('#kc-page-title')?.text.trim() ??
                'Please sign in again.')
          : messages.join('\n'),
      logoutOtherSessions,
    );
  }
}

class IdentityFlow {
  IdentityFlow(this.transaction, {this.passwordChange = false});
  final bool passwordChange;
  final MobileAuthorization transaction;
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  final _cookies = CookieJar();
  String? code;
  void close() => _client.close(force: true);

  Future<IdentityPage?> request(Uri uri, [Map<String, String>? fields]) async {
    for (var hop = 0; hop < 10; hop++) {
      if (transaction.isCallback(uri)) {
        code = transaction.codeFrom(uri, passwordChange: passwordChange);
        return null;
      }
      if (!transaction.isRealmPage(uri)) {
        throw const FormatException('Invalid sign-in destination.');
      }
      if (fields != null &&
          !uri.path.startsWith('${transaction.issuer.path}/login-actions/')) {
        throw const FormatException('Invalid credential destination.');
      }
      final request = await _client.openUrl(
        fields == null ? 'GET' : 'POST',
        uri,
      );
      request.followRedirects = false;
      request.cookies.addAll(await _cookies.loadForRequest(uri));
      request.headers.set('Accept', 'text/html');
      if (fields != null) {
        request.headers.contentType = ContentType(
          'application',
          'x-www-form-urlencoded',
          charset: 'utf-8',
        );
        request.write(Uri(queryParameters: fields).query);
      }
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      final cookies = response.cookies;
      // Android/desktop loopback development may receive Keycloak Secure cookies on HTTP.
      if (uri.scheme == 'http' &&
          ['127.0.0.1', 'localhost', '::1'].contains(uri.host)) {
        for (final cookie in cookies) {
          cookie.secure = false;
        }
      }
      await _cookies.saveFromResponse(uri, cookies);
      if ([301, 302, 303, 307, 308].contains(response.statusCode)) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>().timeout(const Duration(seconds: 15));
        if (location == null ||
            (fields != null && [307, 308].contains(response.statusCode))) {
          throw const FormatException('Unexpected sign-in redirect.');
        }
        uri = uri.resolve(location);
        fields = null;
        continue;
      }
      if (response.headers.contentType?.mimeType != 'text/html') {
        throw const FormatException('Invalid sign-in response.');
      }
      final body = await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 20));
      return IdentityPage.read(body, uri, transaction);
    }
    throw const FormatException('Sign-in redirect limit reached.');
  }
}
