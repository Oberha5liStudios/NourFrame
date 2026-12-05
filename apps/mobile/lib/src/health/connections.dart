part of 'screen.dart';

class ConnectionsPage extends ConsumerStatefulWidget {
  const ConnectionsPage({super.key, this.training = false});
  final bool training;
  @override
  ConsumerState<ConnectionsPage> createState() => _ConnectionsPageState();
}

class _ConnectionsPageState extends ConsumerState<ConnectionsPage> {
  String availability = 'checking', error = '';
  bool busy = false;
  Set<String>? draft;
  HealthController get ctrl => ref.read(healthProvider);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final v = await ctrl.available();
      if (!mounted) return;
      setState(() => availability = v);
      if (widget.training) await run(ctrl.loadHevy);
    });
  }

  Future<void> run(Future<void> Function() f) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await f();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is StateError
              ? e.message.toString()
              : e is DioException &&
                    e.response?.data is Map &&
                    e.response?.data['message'] is String
              ? e.response!.data['message']
              : 'Could not finish. Check the connection or device permissions and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> confirm(String title, String reason, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(reason),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> key() async {
    final v = await showDialog<String>(
      context: context,
      builder: (_) => const _KeyDialog(),
    );
    if (v != null && mounted) await run(() => ctrl.connect(v));
  }

  Future<void> export() async {
    if (!await confirm(
          'Export imported health data?',
          'The JSON file includes your device readings and cached Hevy history. Choose where to save or share it.',
          'Export',
        ) ||
        !mounted) {
      return;
    }
    await run(() async {
      final content = await ctrl.export();
      final bytes = Uint8List.fromList(
        utf8.encode(const JsonEncoder.withIndent('  ').convert(content)),
      );
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/json')],
          fileNameOverrides: ['NourFrame-health.json'],
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    });
  }

  Future<void> viewBackup() async {
    await run(() async {
      final copy = (await ctrl.serverCopy())['mirror'];
      if (!mounted) return;
      final remove = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Server copy'),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Text(
                copy == null
                    ? 'No device summary is stored.'
                    : '${copy['platform'] == 'healthKit' ? 'Apple Health' : 'Health Connect'} · ${(copy['days'] as List).length} daily values\n\n${[for (final v in copy['days']) "${v['day']} · ${metricNames[v['metric']]}  ${metricValue(v['metric'], v['value'])}"].join('\n')}',
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Close'),
            ),
            if (copy != null)
              TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Delete server copy'),
              ),
          ],
        ),
      );
      if (remove == true &&
          mounted &&
          await confirm(
            'Delete the server copy?',
            'This also stops uploads from its current device.',
            'Delete',
          )) {
        await ctrl.deleteServerCopy(copy['consent']);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(healthSettingsProvider).value ?? {},
        cfg = state['config'] ?? {},
        h = state['hevy'] ?? {},
        selected = (cfg['categories'] as List? ?? []).cast<String>(),
        current = draft ?? selected.toSet(),
        name = ctrl.platformName;
    final training = _Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Hevy', style: _heading),
          const SizedBox(height: 6),
          Text(
            h['connected'] == true
                ? 'Connected · read-only imports'
                : h['disconnectPending'] != null
                ? 'Local history removed. Reconnect to finish disconnecting from the server.'
                : h['enabled'] == false
                ? 'Hevy is disabled on this server.'
                : 'Import workouts, routines, exercises and body measurements.',
          ),
          if (h['syncing'] == true) const Text('Workout import in progress.'),
          if (h['lastSync'] != null)
            Text(
              'Last synced ${DateFormat.MMMd().add_jm().format(DateTime.parse(h['lastSync']).toLocal())}',
            ),
          if (h['failure'] != null)
            Text(switch (h['failure']) {
              'reconnect' => 'Hevy needs a new connection.',
              'rate_limited' =>
                'Hevy’s rate limit was reached. Sync will retry later.',
              _ => 'Last sync failed. Saved training history is available.',
            }),
          if (h['connected'] == true) ...[
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: busy ? null : () => run(ctrl.syncHevy),
                  child: const Text('Sync workouts'),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (await confirm(
                            'Disconnect Hevy?',
                            'Remove the saved credential and imported training from NourFrame. Your Hevy account keeps its records.',
                            'Disconnect',
                          )) {
                            await run(ctrl.disconnect);
                          }
                        },
                  child: const Text('Disconnect'),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Share workouts with assistant tools'),
              subtitle: const Text(
                'Allows your connected assistants to read Hevy workouts and strength history.',
              ),
              value: h['share'] == true,
              onChanged: busy ? null : (v) => run(() => ctrl.shareHevy(v)),
            ),
          ] else
            Wrap(
              spacing: 8,
              children: [
                if (h['oauthEnabled'] == true)
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => run(() async {
                            final url = Uri.parse(await ctrl.authorize());
                            if (!await launchUrl(
                              url,
                              mode: LaunchMode.externalApplication,
                            )) {
                              throw StateError('Could not open Hevy.');
                            }
                          }),
                    child: const Text('Sign in with Hevy'),
                  ),
                if (h['enabled'] == true)
                  OutlinedButton(
                    onPressed: busy ? null : key,
                    child: const Text('Use personal Pro key'),
                  ),
              ],
            ),
          TextButton.icon(
            onPressed: busy ? null : () => run(ctrl.loadHevy),
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Check connection'),
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Connections & privacy')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (busy) const LinearProgressIndicator(),
            if (error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (widget.training) training,
            _Section(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: _heading),
                  const SizedBox(height: 6),
                  Text(switch (availability) {
                    'available' =>
                      'Choose categories to read for the last 28 days.',
                    'install' =>
                      'Install or update Health Connect to import readings.',
                    'checking' => 'Checking availability…',
                    _ => 'Device health access is unavailable here.',
                  }),
                  for (final e in metricNames.entries)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(e.value),
                      subtitle: cfg['coverage']?[e.key] == null
                          ? null
                          : Text(cfg['coverage'][e.key]),
                      value: current.contains(e.key),
                      onChanged: availability != 'available' || busy
                          ? null
                          : (v) => setState(() {
                              draft = {...current};
                              if (v == true) {
                                draft!.add(e.key);
                              } else {
                                draft!.remove(e.key);
                              }
                            }),
                    ),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton(
                        onPressed: availability != 'available' || busy
                            ? null
                            : () => run(() async {
                                await ctrl.select(current.toList());
                                if (mounted) setState(() => draft = null);
                              }),
                        child: const Text('Apply permissions'),
                      ),
                      if (selected.isNotEmpty)
                        TextButton(
                          onPressed: busy ? null : () => run(ctrl.read),
                          child: const Text('Sync device now'),
                        ),
                      if (availability != 'unavailable')
                        TextButton(
                          onPressed: busy ? null : () => run(ctrl.settings),
                          child: Text(
                            availability == 'install'
                                ? 'Install Health Connect'
                                : 'System settings',
                          ),
                        ),
                    ],
                  ),
                  if (cfg['lastAttempt'] != null)
                    Text(
                      'Last checked ${DateFormat.MMMd().add_jm().format(at(cfg['lastAttempt']))}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            if (!widget.training) training,
            _Section(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Device data & privacy', style: _heading),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Sync daily summaries to my server'),
                    subtitle: const Text(
                      'Uploads daily values and sources for selected categories. Only the NourFrame mobile client can read this copy.',
                    ),
                    value: cfg['consent'] != null,
                    onChanged:
                        busy || (selected.isEmpty && cfg['consent'] == null)
                        ? null
                        : (v) async {
                            if (v &&
                                !await confirm(
                                  'Enable private server sync?',
                                  'This device will supply the server copy for this account, replacing any earlier device summary.',
                                  'Enable',
                                )) {
                              return;
                            }
                            await run(() => ctrl.backup(v));
                          },
                  ),
                  if (cfg['removeConsent'] != null)
                    const Text(
                      'Server deletion pending. Reconnect and sync to finish.',
                    ),
                  if (cfg['consent'] != null && cfg['backupStatus'] != null)
                    Text(cfg['backupStatus']),
                  Wrap(
                    spacing: 6,
                    children: [
                      TextButton(
                        onPressed: busy ? null : viewBackup,
                        child: const Text('View server copy'),
                      ),
                      TextButton(
                        onPressed: busy ? null : export,
                        child: const Text('Export data'),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () async {
                                if (await confirm(
                                  'Delete imported device data?',
                                  'Clears device readings, stops imports and removes this device’s linked server copy when connected.',
                                  'Delete',
                                )) {
                                  await run(() async {
                                    await ctrl.clearDevice();
                                    if (mounted) setState(() => draft = null);
                                  });
                                }
                              },
                        child: const Text('Delete device imports'),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () async {
                                if (await confirm(
                                  'Revoke device access?',
                                  Platform.isIOS
                                      ? 'Clears imported readings. In Apple Health, open your profile, Apps and Services, then NourFrame to turn off read access.'
                                      : 'Clears imported readings and revokes NourFrame’s Health Connect permissions.',
                                  'Continue',
                                )) {
                                  await run(() async {
                                    await ctrl.revoke();
                                    if (mounted) setState(() => draft = null);
                                  });
                                }
                              },
                        child: const Text('Revoke access'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KeyDialog extends StatefulWidget {
  const _KeyDialog();
  @override
  State<_KeyDialog> createState() => _KeyDialogState();
}

class _KeyDialogState extends State<_KeyDialog> {
  final input = TextEditingController();
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Connect a Hevy Pro account'),
    content: TextField(
      controller: input,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      decoration: const InputDecoration(labelText: 'Personal API key'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, input.text.trim()),
        child: const Text('Connect'),
      ),
    ],
  );
}
