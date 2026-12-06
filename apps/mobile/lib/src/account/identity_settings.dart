import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';
import '../services/auth_service.dart';
import '../services/mobile_authorization.dart';
import '../wellness/routine.dart' show ask;
import 'native_sign_in.dart';

class IdentitySettings extends ConsumerStatefulWidget {
  const IdentitySettings({super.key});
  @override
  ConsumerState<IdentitySettings> createState() => _IdentitySettingsState();
}

class _IdentitySettingsState extends ConsumerState<IdentitySettings> {
  Map<String, dynamic>? profile;
  List<Map<String, dynamic>> apps = [], sessions = [];
  final first = TextEditingController(),
      last = TextEditingController(),
      email = TextEditingController();
  bool busy = true;
  String? message;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    first.dispose();
    last.dispose();
    email.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final api = ref.read(apiProvider);
      final result = await Future.wait([
        api.identityAccount(),
        api.identityAccount(path: ['applications']),
        api.identityAccount(path: ['sessions']),
      ]);
      if (!mounted) return;
      profile = Map<String, dynamic>.from(result[0] as Map);
      first.text = profile!['firstName'] ?? '';
      last.text = profile!['lastName'] ?? '';
      email.text = profile!['email'] ?? '';
      apps = (result[1] as List)
          .whereType<Map<String, dynamic>>()
          .where((a) => a['consent'] != null)
          .toList();
      sessions = (result[2] as List).whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      message = 'Could not load account settings. Check your connection and sign in again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> act(Future<void> Function() work, String success) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await work();
      if (!mounted) return;
      message = success;
      await load();
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          message =
              'Could not save the change. Check your details and try again.';
        });
      }
    }
  }

  Future<void> changePassword() async {
    final transaction = MobileAuthorization(
      Uri.parse(AuthService.issuer),
      AuthService.clientId,
      Uri.parse(AuthService.redirectUrl),
      ['openid'],
    );
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (c) => NativeSignIn(
          transaction: transaction,
          changePassword: true,
          accountUsername: profile?['username'] as String?,
          onDone: (code) => Navigator.pop(c, code),
        ),
      ),
    );
    if (mounted && code != null) {
      setState(() => message = 'Your password was updated.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account settings')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (busy) const LinearProgressIndicator(),
        if (message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(message!),
          ),
        if (!busy && profile == null)
          OutlinedButton(
            onPressed: () => setState(() {
              busy = true;
              message = null;
              load();
            }),
            child: const Text('Try again'),
          ),
        if (profile != null) ...[
          Text('Profile', style: Theme.of(context).textTheme.titleLarge),
          for (final field in [
            (first, 'First name'),
            (last, 'Last name'),
            (email, 'Email'),
          ])
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextField(
                controller: field.$1,
                enabled: !busy,
                keyboardType: field.$1 == email
                    ? TextInputType.emailAddress
                    : TextInputType.name,
                decoration: InputDecoration(labelText: field.$2),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: busy
                ? null
                : () => act(() async {
                    await ref
                        .read(apiProvider)
                        .identityAccount(
                          method: 'POST',
                          data: {
                            'username': profile!['username'],
                            'firstName': first.text.trim(),
                            'lastName': last.text.trim(),
                            'email': email.text.trim(),
                            if (profile!['attributes'] != null)
                              'attributes': profile!['attributes'],
                          },
                        );
                  }, 'Profile saved.'),
            child: const Text('Save profile'),
          ),
        ],
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Change password'),
          onTap: busy || profile == null ? null : changePassword,
        ),
        if (profile != null) ...[
          Text('Connected apps', style: Theme.of(context).textTheme.titleLarge),
          if (apps.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No connected apps.'),
            ),
          for (final a in apps)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(a['clientName'] ?? a['clientId']),
              trailing: TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (await ask(
                              context,
                              'Disconnect this app?',
                              'It will need your permission to connect again.',
                              'Disconnect',
                            ) &&
                            mounted) {
                          await act(() async {
                            await ref
                                .read(apiProvider)
                                .identityAccount(
                                  method: 'DELETE',
                                  path: [
                                    'applications',
                                    a['clientId'] as String,
                                    'consent',
                                  ],
                                );
                          }, 'App disconnected.');
                        }
                      },
                child: const Text('Disconnect'),
              ),
            ),
          const SizedBox(height: 20),
          Text(
            'Signed-in sessions',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          for (final s in sessions)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.devices),
              title: Text(
                s['current'] == true
                    ? 'Current session'
                    : (s['browser'] as String?) ?? 'Device session',
              ),
              trailing: s['current'] == true
                  ? null
                  : TextButton(
                      onPressed: busy
                          ? null
                          : () async {
                              if (await ask(
                                    context,
                                    'Sign out this session?',
                                    'This device will need to sign in again.',
                                    'Sign out',
                                  ) &&
                                  mounted) {
                                await act(() async {
                                  await ref
                                      .read(apiProvider)
                                      .identityAccount(
                                        method: 'DELETE',
                                        path: ['sessions', s['id'] as String],
                                      );
                                }, 'Session signed out.');
                              }
                            },
                      child: const Text('Sign out'),
                    ),
            ),
        ],
      ],
    ),
  );
}
