import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthos/src/database/app_database.dart';
import 'package:healthos/src/planner/screen.dart';
import 'package:healthos/src/providers.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final cases = {
    'recipe': {
      'instructions': '1. Drain the beans.\nWarm them with the rice.',
      'ingredients': [
        {
          'name': 'Beans',
          'amount': 125,
          'unit': 'g',
          'state': 'cooked',
          'excluded': true,
        },
      ],
      'cookMinutes': 5,
    },
    'restaurant': {
      'restaurant': true,
      'restaurantName': 'Fixture Cafe',
      'orderInstructions': 'Small bowl, salsa on the side.',
      'instructions': 'Should never appear on an order.',
    },
    'legacy': <String, dynamic>{},
  };
  for (final item in cases.entries) {
    testWidgets('open a scheduled ${item.key} meal in Planner', (tester) async {
      final now = DateTime.now(), monday = plannerMonday(now);
      final meal = plannedRow({
        'id': 'm',
        'mealPlanId': 'p',
        'scheduledAt': now.toUtc().toIso8601String(),
        'timeZone': 'UTC',
        'category': 'lunch',
        'name': 'Bean bowl',
        'portionDescription': 'One bowl',
        'nutrients': {'caloriesKcal': 400},
        'details': item.value,
      }, true);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            weekMealsProvider(monday).overrideWith((_) => Stream.value([meal])),
            plannerDocsProvider.overrideWith((_) => Stream.value([])),
            targetsProvider.overrideWith((_) => Stream.value(null)),
          ],
          child: MaterialApp(
            home: Scaffold(body: PlannerScreen(onProfile: (_) {})),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final card = find.text('Bean bowl');
      await tester.scrollUntilVisible(
        card,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.text('Mark as eaten'), findsOneWidget);
      if (item.key == 'restaurant') {
        expect(find.text('Order at Fixture Cafe'), findsOneWidget);
        expect(find.text('Small bowl, salsa on the side.'), findsOneWidget);
        expect(find.text('How to make it'), findsNothing);
        expect(find.text('Should never appear on an order.'), findsNothing);
      } else if (item.key == 'recipe') {
        expect(find.textContaining('Beans (cooked)'), findsOneWidget);
        expect(find.text('Drain the beans.'), findsOneWidget);
        expect(find.text('Warm them with the rice.'), findsOneWidget);
        expect(find.text('5 min cooking'), findsOneWidget);
      } else {
        expect(
          find.text('No cooking instructions saved for this meal.'),
          findsOneWidget,
        );
      }
      expect(jsonDecode(meal.detailsJson), item.value);
    });
  }
}
