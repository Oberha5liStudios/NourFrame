import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../database/app_database.dart';
import '../providers.dart';
import '../services/auth_service.dart';
import '../wellness/routine.dart' show Panel, heading, ask;

import 'device_lock.dart';

class AccountPage extends ConsumerStatefulWidget {
  const AccountPage({super.key});
  @override
  ConsumerState<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends ConsumerState<AccountPage> {
  bool busy = false;
  Map<String, dynamic>? status;
  String? message;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final result = await ref.read(apiProvider).accountStatus();
      if (mounted) setState(() => status = result);
    } catch (_) {
      if (mounted) {
        setState(
          () => message =
              'Connect to your NourFrame server to manage account settings.',
        );
      }
    }
  }

  Future<void> act(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) {
        setState(
          () => message =
              'Could not finish. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> export(bool server) async {
    if (!await ask(
          context,
          'Export personal data?',
          'The file can contain health records, photos and precise routes. Choose a private destination.',
          'Export',
        ) ||
        !mounted) {
      return;
    }
    await act(() async {
      final db = ref.read(databaseProvider), api = ref.read(apiProvider);
      final dir = await getTemporaryDirectory();
      final folder = await Directory('${dir.path}/nourframe-${db.filename}')
          .create(recursive: true);
      final file = File(
        '${folder.path}/NourFrame-${server ? 'server' : 'device'}.ndjson',
      );
      try {
        if (server) {
          await api.exportServer(file);
        } else {
          final sink = file.openWrite();
          try {
            await db.exportDevice(sink);
          } finally {
            await sink.close();
          }
        }
        if (!mounted) return;
        final box = context.findRenderObject() as RenderBox;
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: 'application/x-ndjson')],
            sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
          ),
        );
      } finally {
        if (await file.exists()) await file.delete();
      }
    });
  }

  Future<void> erase() async {
    String confirmation = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: const Text('Delete your account?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Your account records, private files and data on this phone will be erased. This includes unsynced changes. Export anything you want to keep first.',
                ),
                const SizedBox(height: 12),
                TextField(
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: 'Type DELETE'),
                  onChanged: (v) => update(() => confirmation = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: confirmation == 'DELETE'
                  ? () => Navigator.pop(c, true)
                  : null,
              child: const Text('Delete account'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await act(() async {
      final wipe = ref.read(eraseLocalAccountProvider);
      await ref.read(apiProvider).deleteAccount();
      await wipe();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account & privacy')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Panel([
          heading('Your data'),
          const SizedBox(height: 8),
          const Text(
            'The device export includes offline records and local routes. The server export includes synced history and original attachments.',
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.phone_android),
            title: const Text('Export device data'),
            onTap: busy ? null : () => export(false),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.download_outlined),
            title: const Text('Export server data'),
            onTap: busy ? null : () => export(true),
          ),
        ]),
        Panel([
          heading('Assistant access'),
          if (status == null)
            TextButton(
              onPressed: busy ? null : () => act(load),
              child: const Text('Check server settings'),
            )
          else
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Allow connected assistants'),
              subtitle: const Text(
                'Assistants also need authorized sign-in scopes. Walk and Hevy sharing controls still apply.',
              ),
              value: status!['assistantAccess'] == true,
              onChanged: busy
                  ? null
                  : (on) => act(() async {
                      await ref.read(apiProvider).setAssistantAccess(on);
                      await load();
                    }),
            ),
          if (status != null)
            Text(
              'The server keeps audit events for ${status!['auditRetentionDays']} days.',
            ),
        ]),
        Panel([
          heading('Account'),
          if (DeviceLockSettings.of(context) case final lock?)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Biometric unlock'),
              subtitle: const Text(
                'Use your fingerprint or enrolled biometric when you return to NourFrame.',
              ),
              value: lock.enabled,
              onChanged: busy
                  ? null
                  : (on) => act(() async {
                      final ok = await lock.change(on);
                      if (mounted && !ok) {
                        setState(
                          () => message = 'Check that a biometric is enrolled in Android Settings and try again.',
                        );
                      }
                    }),
            ),
          if (!AuthService.developmentBypass)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Manage sign-in and connected apps'),
              onTap: () => launchUrl(
                Uri.parse('${AuthService.issuer}/account'),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Privacy policy'),
            onTap: () => act(() async {
              final uri = ref.read(apiProvider).privacyUrl;
              if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
                throw StateError('Unavailable');
              }
            }),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Delete account',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            onTap: busy ? null : erase,
          ),
        ]),
        if (busy) const LinearProgressIndicator(),
        if (message != null) Text(message!),
      ],
    ),
  );
}
