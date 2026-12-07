import '../branding.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../services/auth_service.dart';

class DeviceLockSettings extends InheritedWidget {
  const DeviceLockSettings({
    super.key,
    required this.enabled,
    required this.change,
    required super.child,
  });
  final bool enabled;
  final Future<bool> Function(bool) change;

  static DeviceLockSettings? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DeviceLockSettings>();
  @override
  bool updateShouldNotify(DeviceLockSettings oldWidget) =>
      enabled != oldWidget.enabled;
}

class DeviceLockGate extends StatefulWidget {
  const DeviceLockGate({
    super.key,
    required this.child,
    required this.onSignOut,
    required this.authService,
    this.now = DateTime.now,
  });
  final Widget child;
  final AuthService authService;
  final DateTime Function() now;
  final Future<void> Function() onSignOut;
  @override
  State<DeviceLockGate> createState() => _DeviceLockGateState();
}

class _DeviceLockGateState extends State<DeviceLockGate>
    with WidgetsBindingObserver {
  static const keyName = AuthService.biometricSetting;
  static const timeout = Duration(minutes: 30);
  static const storage = FlutterSecureStorage();
  final auth = LocalAuthentication();
  bool? enabled;
  bool locked = true;
  bool busy = false;
  bool background = false;
  DateTime? leftAt;
  String? error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  Future<void> load() async {
    try {
      final verified = widget.authService.justAuthenticated;
      widget.authService.justAuthenticated = false;
      final on = await storage.read(key: keyName) == 'yes';
      final saved = on && !verified
          ? await storage.read(key: AuthService.biometricLastActive)
          : null;
      if (mounted) {
        setState(() {
          enabled = on;
          locked =
              on && !verified && !withinTimeout(DateTime.tryParse(saved ?? ''));
        });
        if (on && !locked && (background || verified)) {
          await rememberActive(background ? leftAt! : widget.now());
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Could not read the unlock setting.';
        });
      }
    }
  }

  bool withinTimeout(DateTime? instant) {
    if (instant == null) return false;
    final elapsed = widget.now().difference(instant);
    return !elapsed.isNegative && elapsed < timeout;
  }

  Future<void> rememberActive(DateTime instant) async {
    try {
      await storage.write(
        key: AuthService.biometricLastActive,
        value: instant.toUtc().toIso8601String(),
      );
    } on Exception {
      // The in-memory deadline still applies. A cold start uses the last saved time.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && background) {
      background = false;
      if (enabled == true && !locked && !withinTimeout(leftAt)) {
        setState(() => locked = true);
      }
    } else if (!background &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden)) {
      background = true;
      leftAt = widget.now();
      if (enabled == true && !locked) rememberActive(leftAt!);
    }
  }

  Future<bool> authenticate() => auth.authenticate(
    // local_auth_android requires a nonempty reason. Leave the description visually blank.
    localizedReason: ' ',
    biometricOnly: true,
    persistAcrossBackgrounding: false,
  );

  Future<bool> change(bool next) async {
    if (busy) return false;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (!await authenticate() || !mounted || background) return false;
      if (next) {
        await rememberActive(widget.now());
        await storage.write(key: keyName, value: 'yes');
      } else {
        await storage.delete(key: keyName);
        await storage.delete(key: AuthService.biometricLastActive);
      }
      if (mounted) {
        setState(() {
          enabled = next;
          locked = next && background;
        });
      }
      return true;
    } on Exception {
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> unlock() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (await authenticate() && mounted && !background) {
        setState(() => locked = false);
        await rememberActive(widget.now());
      }
    } on Exception {
      if (mounted) {
        setState(
          () => error = 'Could not verify your biometric. Try again, or sign out to use your account.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (enabled == false || (enabled == true && !locked)) {
      return DeviceLockSettings(
        enabled: enabled!,
        change: change,
        child: widget.child,
      );
    }
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (enabled == null && error == null)
                  const CircularProgressIndicator()
                else ...[
                  const SunriseBowl(size: 64),
                  const SizedBox(height: 16),
                  Text(
                    'Tamble is locked',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(error!),
                    ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: busy ? null : (enabled == null ? load : unlock),
                    child: Text(
                      enabled == null ? 'Retry' : 'Unlock with biometrics',
                    ),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            setState(() => busy = true);
                            try {
                              await widget.onSignOut();
                            } finally {
                              if (mounted) setState(() => busy = false);
                            }
                          },
                    child: const Text('Sign out'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
