import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthos/src/app.dart';

void main() {
  testWidgets('shows the secure sign-in experience', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionProvider.overrideWith((ref) async => null)],
      child: const HealthOsApp(),
    ));
    await tester.pump();
    expect(find.text('NourFrame'), findsOneWidget);
    expect(find.text('Sign in securely'), findsOneWidget);
  });
}
