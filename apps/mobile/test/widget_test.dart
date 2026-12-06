import 'dart:async';

import 'package:drift/native.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:healthos/src/auto_sync.dart';
import 'package:healthos/src/database/app_database.dart';
import 'package:healthos/src/health/controller.dart';
import 'package:healthos/src/health/screen.dart';
import 'package:healthos/src/services/auth_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthos/src/app.dart';

class _WalkLocation extends GeolocatorPlatform {
  final positions = StreamController<Position>(onCancel: () async {});

  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      positions.stream;
}

void main() {
  testWidgets('every tab opens the same profile menu and connections page', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(
            (_) async => const AuthSession(accessToken: 'development-bypass'),
          ),
          databaseProvider.overrideWithValue(db),
          foregroundHealthProvider.overrideWith((_) {}),
          foregroundSyncProvider.overrideWith((_) {}),
        ],
        child: const HealthOsApp(),
      ),
    );
    await tester.pumpAndSettle();
    for (final label in [
      'Today',
      'Nutrition',
      'Planner',
      'Progress',
      'Health',
      'Walks',
    ]) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      final tiles = find.descendant(of: sheet, matching: find.byType(ListTile));
      expect(
        tester
            .widgetList<ListTile>(tiles)
            .map((tile) => (tile.title as Text).data),
        [
          'Connections & privacy',
          'Meal reminders',
          'Account & privacy',
          'Sign out',
        ],
        reason: label,
      );
      await tester.tap(find.text('Connections & privacy'));
      await tester.pumpAndSettle();
      expect(find.byType(ConnectionsPage), findsOneWidget, reason: label);
      GoRouter.of(tester.element(find.byType(ConnectionsPage))).pop();
      await tester.pumpAndSettle();
      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      final selected =
          bar.destinations[bar.selectedIndex] as NavigationDestination;
      expect(selected.label, label);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('shows the secure sign-in experience', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWith((ref) async => null)],
        child: const HealthOsApp(),
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('Tamble'), findsOneWidget);
    expect(find.text('Sign in securely'), findsOneWidget);
  });

  testWidgets(
    'Quick weigh-in is visible on entry and saves once',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const MaterialApp(home: Scaffold(body: TodayScreen())),
        ),
      );
      await tester.pumpAndSettle();
      final quickWeighIn = find.text('Quick weigh-in');
      expect(quickWeighIn.hitTestable(), findsOneWidget);
      await tester.tap(quickWeighIn);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '10');
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(
        find.text('Enter a weight between 44 and 1543 lb.'),
        findsOneWidget,
      );
      expect(await db.select(db.localWeighIns).get(), isEmpty);

      await tester.enterText(find.byType(TextField), '160');
      await tester.tap(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      final weight = await db.select(db.localWeighIns).getSingle();
      expect(weight.kilograms, closeTo(72.5748, .0001));
      final pending = await db.select(db.syncOutbox).getSingle();
      expect(pending.operation, 'logWeighIn');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    },
  );

  testWidgets(
    'Walks keeps recording across tab changes and shows the finished session',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final location = _WalkLocation();
      final original = GeolocatorPlatform.instance;
      GeolocatorPlatform.instance = location;
      addTearDown(() => GeolocatorPlatform.instance = original);
      addTearDown(location.positions.close);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            sessionProvider.overrideWith(
              (_) async => const AuthSession(accessToken: 'development-bypass'),
            ),
            foregroundSyncProvider.overrideWith((_) {}),
            foregroundHealthProvider.overrideWith((_) {}),
          ],
          child: const HealthOsApp(),
        ),
      );
      await tester.pumpAndSettle();
      Finder tab(String name) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(name),
      );
      Future<void> tap(Finder widget) async {
        await tester.tap(widget);
        await tester.pumpAndSettle();
      }

      await tap(tab('Walks'));
      expect(find.bySemanticsLabel('Tamble'), findsOneWidget);
      await tap(find.byTooltip('Profile'));
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Account & privacy'), findsOneWidget);
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      await tap(find.text('28 days'));
      expect(find.textContaining('Previous 28 days'), findsOneWidget);
      await tap(find.text('Start walk'));
      await tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Start walk'),
        ),
      );
      expect(location.positions.hasListener, isTrue);
      await tap(tab('Health'));
      expect(find.text('Walk recording'), findsOneWidget);
      expect(location.positions.hasListener, isTrue);
      await tap(find.text('Walk recording'));
      expect(find.text('Recording walk'), findsOneWidget);
      expect(find.text('Walk recording'), findsNothing);
      await tester.ensureVisible(find.text('Finish'));
      await tap(find.text('Finish'));
      await tap(find.text('Save walk'));
      expect(location.positions.hasListener, isFalse);

      final savedWalk = find.ancestor(
        of: find.byIcon(Icons.route_outlined),
        matching: find.byType(ListTile),
      );
      expect(await db.select(db.wellnessEntries).get(), hasLength(1));
      await tester.scrollUntilVisible(
        savedWalk,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(savedWalk);
      expect(find.text('Walk details'), findsOneWidget);
      await tap(tab('Walks'));
      expect(find.text('Start walk').hitTestable(), findsOneWidget);
      await tap(tab('Health'));
      GoRouter.of(tester.element(tab('Health'))).go('/health/walks');
      await tester.pumpAndSettle();
      expect(find.text('Start walk').hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    },
  );

  testWidgets('bottom tabs reopen at the top and leave nested screens', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(
            (_) async => const AuthSession(accessToken: 'development-bypass'),
          ),
          databaseProvider.overrideWithValue(db),
          foregroundHealthProvider.overrideWith((_) {}),
          foregroundSyncProvider.overrideWith((_) {}),
        ],
        child: const HealthOsApp(),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tab(String label) async {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
    }

    await tab('Health');
    final list = find
        .descendant(
          of: find.byType(HealthScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    double offset() => tester.state<ScrollableState>(list).position.pixels;
    Future<void> scrollDown() async {
      await tester.drag(list, const Offset(0, -320));
      await tester.pumpAndSettle();
      expect(offset(), greaterThan(0));
    }

    await scrollDown();
    await tab('Health');
    expect(offset(), 0);
    await scrollDown();
    await tab('Today');
    await tab('Health');
    expect(offset(), 0);

    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Connections & privacy'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectionsPage), findsOneWidget);
    await tab('Health');
    expect(find.byType(ConnectionsPage), findsNothing);
    expect(offset(), 0);

    expect(find.widgetWithText(OutlinedButton, 'Daily routine'), findsNothing);
    await tester.ensureVisible(find.text('+500 mL'));
    await tester.tap(find.text('+500 mL'));
    await tester.pumpAndSettle();
    expect(find.text('500 mL'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Add supplement'));
    await tester.tap(find.byTooltip('Add supplement'));
    await tester.pumpAndSettle();
    expect(find.text('Daily reminders'), findsOneWidget);
    await tab('Today');
    await tester.scrollUntilVisible(
      find.text('View all'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    expect(find.text('Daily routine').hitTestable(), findsOneWidget);
    expect(find.text('+500 mL').hitTestable(), findsOneWidget);
    expect(find.text('500 mL'), findsOneWidget);
    await tab('Health');
    expect(find.byTooltip('Profile').hitTestable(), findsOneWidget);

    await tab('Progress');
    await tester.tap(find.text('Current Weight'));
    await tester.pumpAndSettle();
    expect(find.text('Show kg'), findsOneWidget);
    await tab('Today');
    await tab('Progress');
    expect(find.text('Show kg'), findsNothing);
    expect(find.text('Current Weight').hitTestable(), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    // Let Drift finish cancelling the screen subscriptions before closing the database.
    await tester.pump(const Duration(milliseconds: 1));
  });
}
