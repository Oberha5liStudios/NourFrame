import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthos/src/services/foreground_sync.dart';

void main() {
  testWidgets(
    'checks on opening, ticks and resume without overlapping or polling while paused',
    (tester) async {
      var active = true, checks = 0;
      final slow = Completer<void>();
      final loop = ForegroundSync(() => active, () async {
        checks++;
        if (checks == 1) await slow.future;
      });
      await tester.pump(Duration.zero);
      expect(checks, 1);
      await tester.pump(const Duration(seconds: 20));
      expect(checks, 1);
      slow.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      expect(checks, 2);
      active = false;
      loop.localEdit();
      await tester.pump(const Duration(seconds: 20));
      expect(checks, 2);
      active = true;
      await loop.run();
      expect(checks, 3);
      loop.localEdit();
      await tester.pump(const Duration(seconds: 1));
      expect(checks, 4);
      loop.dispose();
      await tester.pump(const Duration(seconds: 20));
      expect(checks, 4);
    },
  );

  test(
    'unchanged versions skip pulls, pending edits flush and failed pulls retry',
    () async {
      final seen = SyncRevision();
      final calls = <String>[];
      Future<void> pull() async {
        calls.add('pulled');
      }

      await seen.refresh('a', pull);
      await seen.refresh('a', pull);
      expect(calls.length, 1);
      await seen.refresh('a', pull, pending: true);
      await expectLater(
        seen.refresh('b', () async => throw StateError('offline')),
        throwsStateError,
      );
      await seen.refresh('b', pull);
      await seen.refresh('b', pull);
      expect(calls.length, 3);
    },
  );
}
