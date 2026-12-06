import 'dart:async';

/// Runs one foreground check at a time, including checks requested on resume
/// or after a local edit. A slow or offline check never queues timer ticks.
class ForegroundSync {
  ForegroundSync(this.isForeground, this.check) {
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => run());
    _wake = Timer(Duration.zero, run);
  }

  final bool Function() isForeground;
  final Future<void> Function() check;
  late final Timer _timer;
  Timer? _wake;
  bool _busy = false, _disposed = false;

  void localEdit() {
    _wake?.cancel();
    _wake = Timer(const Duration(seconds: 1), run);
  }

  Future<void> run() async {
    if (_disposed || _busy || !isForeground()) return;
    _busy = true;
    try {
      await check();
    } catch (_) {
      // Failed checks leave the local cache and outbox available for retry.
    } finally {
      _busy = false;
    }
  }

  void dispose() {
    _disposed = true;
    _timer.cancel();
    _wake?.cancel();
  }
}

/// Remember the revision observed *before* a successful pull so edits that
/// arrive while records are being downloaded are visible on the next poll.
class SyncRevision {
  String? _saved;
  Future<void> refresh(
    String version,
    Future<void> Function() pull, {
    bool pending = false,
  }) async {
    if (!pending && version == _saved) return;
    await pull();
    _saved = version;
  }
}
