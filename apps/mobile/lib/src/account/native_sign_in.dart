import '../branding.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/identity_flow.dart';
import '../services/mobile_authorization.dart';

class NativeSignIn extends StatefulWidget {
  const NativeSignIn({
    super.key,
    required this.transaction,
    required this.onDone,
    this.changePassword = false,
    this.accountUsername,
  });
  final MobileAuthorization transaction;
  final ValueChanged<String?> onDone;
  final bool changePassword;
  final String? accountUsername;
  @override
  State<NativeSignIn> createState() => _NativeSignInState();
}

class _NativeSignInState extends State<NativeSignIn> {
  late final flow = IdentityFlow(
    widget.transaction,
    passwordChange: widget.changePassword,
  );
  IdentityPage? page;
  String? error;
  final fields = <String, TextEditingController>{};
  bool busy = false, finished = false;
  bool logoutOtherSessions = false;

  @override
  void initState() {
    super.initState();
    start();
  }

  Uri get startUri {
    final uri = widget.transaction.start;
    return widget.changePassword
        ? uri.replace(
            queryParameters: {
              ...uri.queryParameters,
              'kc_action': 'UPDATE_PASSWORD',
              if (widget.accountUsername != null)
                'login_hint': widget.accountUsername!,
            },
          )
        : uri;
  }

  void start() => load(startUri);
  void finish(String? code) {
    if (finished) return;
    finished = true;
    widget.onDone(code);
  }

  @override
  void dispose() {
    flow.close();
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> load(Uri target, [Map<String, String>? values]) async {
    if (busy || finished) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final next = await flow.request(target, values);
      if (!mounted || finished) return;
      if (next == null) {
        finish(flow.code);
        return;
      }
      for (final c in fields.values) {
        c.dispose();
      }
      fields.clear();
      for (final field in next.fields) {
        fields[field.name] = TextEditingController(
          text: field.name == 'username' && widget.accountUsername != null
              ? widget.accountUsername
              : field.initial,
        );
      }
      setState(() {
        page = next;
        logoutOtherSessions = next.logoutOtherSessions ?? false;
      });
    } on Exception {
      if (mounted) {
        setState(() {
          error = 'Could not complete this sign-in step. Check your connection and start again.';
        });
      }
    } finally {
      if (mounted && !finished) setState(() => busy = false);
    }
  }

  Future<void> useRecoveryLink() async {
    String entered = '';
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Use your email link'),
        content: TextField(
          onChanged: (s) => entered = s,
          autocorrect: false,
          enableSuggestions: false,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Link from your Tamble email',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, entered.trim()),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (!mounted || value == null) return;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !widget.transaction.isRealmPage(uri) ||
        uri.path !=
            '${widget.transaction.issuer.path}/login-actions/action-token' ||
        !uri.queryParameters.containsKey('key')) {
      setState(
        () => error =
            'Use the verification or recovery link from your Tamble email.',
      );
      return;
    }
    await load(uri);
  }

  @override
  Widget build(BuildContext context) {
    final p = page;
    void submit() {
      if (p?.action != null) {
        load(p!.action!, {
          ...p.hidden,
          if (p.logoutOtherSessions != null && logoutOtherSessions)
            'logout-sessions': 'on',
          for (final entry in fields.entries) entry.key: entry.value.text,
        });
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const BrandMark(height: 30),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => finish(null),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (busy) const LinearProgressIndicator(),
            const SizedBox(height: 20),
            Text(
              p?.title ?? 'Sign in',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            if (p?.message.isNotEmpty == true)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(p!.message),
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (p != null)
              AutofillGroup(
                child: Column(
                  children: [
                    for (final f in p.fields)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: TextField(
                          key: ValueKey('${p.title}-${f.name}'),
                          controller: fields[f.name],
                          enabled: !busy,
                          readOnly:
                              f.name == 'username' &&
                              widget.accountUsername != null,
                          decoration: InputDecoration(labelText: f.label),
                          obscureText: f.type == 'password',
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: [
                            if (f.type == 'password')
                              (f.autofill == 'new-password' ||
                                      p.title == 'Create account' ||
                                      p.title == 'Set a new password')
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password
                            else if (f.name == 'username')
                              AutofillHints.username
                            else if (f.name == 'email')
                              AutofillHints.email
                            else if (f.name == 'otp')
                              AutofillHints.oneTimeCode,
                          ],
                          keyboardType:
                              f.name == 'email' || f.name == 'username'
                              ? TextInputType.emailAddress
                              : f.name == 'otp'
                              ? TextInputType.number
                              : TextInputType.text,
                          onSubmitted: f == p.fields.last
                              ? (_) => submit()
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            if (p?.logoutOtherSessions != null)
              CheckboxListTile(
                title: const Text('Sign out of other sessions'),
                value: logoutOtherSessions,
                onChanged: busy
                    ? null
                    : (value) =>
                          setState(() => logoutOtherSessions = value ?? false),
              ),
            const SizedBox(height: 24),
            if (p?.action != null)
              FilledButton(
                onPressed: busy ? null : submit,
                child: Text(p!.title == 'Sign in' ? 'Sign in' : 'Continue'),
              ),
            if (p != null && !widget.changePassword)
              for (final link in p.links.entries)
                TextButton(
                  onPressed: busy ? null : () => load(link.value),
                  child: Text(link.key),
                ),
            if (p?.title == 'Reset password' || (p != null && p.action == null))
              TextButton(
                onPressed: busy ? null : useRecoveryLink,
                child: const Text('Use a link from your email'),
              ),
            if (error != null || (p != null && p.action == null))
              TextButton(
                onPressed: busy ? null : start,
                child: const Text('Return to sign-in'),
              ),
          ],
        ),
      ),
    );
  }
}
