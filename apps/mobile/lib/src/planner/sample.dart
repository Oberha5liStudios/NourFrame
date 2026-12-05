part of 'screen.dart';

/// A user-invoked fixture in the Android development preview.
Future<(String, String)> _sampleDay(
  AppDatabase db,
  DateTime day,
  String zone,
) => db.transaction(() async {
  final id = plannerId(), week = plannerDate(plannerMonday(day));
  Json ingredient(String name, num amount, String unit, String department) => {
    'name': name,
    'amount': amount,
    'unit': unit,
    'department': department,
    'state': 'unspecified',
    'excluded': false,
  };
  final meals = [
    (
      'Berry overnight oats',
      'breakfast',
      8,
      0,
      'oats',
      365,
      15,
      50,
      12,
      [
        ingredient('Rolled oats', 45, 'g', 'Pantry'),
        ingredient('Berries', 75, 'g', 'Produce'),
        ingredient('Greek yogurt', 90, 'g', 'Dairy'),
      ],
    ),
    (
      'Lemon chicken grain bowl',
      'lunch',
      12,
      30,
      'chicken',
      510,
      38,
      52,
      17,
      [
        ingredient('Chicken breast', 130, 'g', 'Meat'),
        ingredient('Quinoa', 60, 'g', 'Pantry'),
        ingredient('Cucumber', .5, 'each', 'Produce'),
        ingredient('Lemon', .5, 'each', 'Produce'),
      ],
    ),
    (
      'Peach yogurt with almonds',
      'snack',
      15,
      0,
      'yogurt',
      210,
      16,
      24,
      6,
      [
        ingredient('Greek yogurt', 140, 'g', 'Dairy'),
        ingredient('Peach', 1, 'each', 'Produce'),
        ingredient('Almonds', 12, 'g', 'Pantry'),
      ],
    ),
    (
      'Roasted salmon and broccoli',
      'dinner',
      18,
      30,
      'salmon',
      560,
      35,
      51,
      23,
      [
        ingredient('Salmon', 140, 'g', 'Seafood'),
        ingredient('Broccoli', 100, 'g', 'Produce'),
        ingredient('Brown rice', 60, 'g', 'Pantry'),
      ],
    ),
  ];
  for (final (name, category, h, m, photo, kcal, p, c, f, ingredients)
      in meals) {
    await db.addMeal(
      week,
      zone,
      {
        'id': plannerId(),
        'name': name,
        'category': category,
        'timeZone': zone,
        'scheduledAt': DateTime(
          day.year,
          day.month,
          day.day,
          h,
          m,
        ).toUtc().toIso8601String(),
        'portionDescription': '1 sample serving · estimated nutrition',
        'nutrients': {
          'caloriesKcal': kcal,
          'proteinGrams': p,
          'carbohydrateGrams': c,
          'fatGrams': f,
          'fiberGrams': null,
        },
        'details': {
          'photoPreset': photo,
          'household': category == 'dinner' ? 3 : 1,
          'ingredients': ingredients,
        },
      },
      planId: id,
      title: 'Sample day',
    );
  }
  final rows = await (db.select(
    db.localPlannedMeals,
  )..where((r) => r.mealPlanId.equals(id))).get();
  final list = await db.createList(
    week,
    'Sample groceries',
    shoppingNeeds(rows, [], {}, false, []),
  );
  return (id, list);
});

class _MealThumbnail extends StatelessWidget {
  const _MealThumbnail(this.meal);
  final LocalPlannedMeal meal;
  @override
  Widget build(BuildContext context) {
    final detail = jsonDecode(meal.detailsJson);
    final align = const {
      'oats': Alignment.topLeft,
      'chicken': Alignment.topRight,
      'salmon': Alignment.bottomLeft,
      'yogurt': Alignment.bottomRight,
    }[detail['photoPreset']];
    if (align == null || detail['imageUrl'] != null) {
      return FoodThumbnail(url: detail['imageUrl']);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox.square(
        dimension: 44,
        child: OverflowBox(
          alignment: align,
          minWidth: 88,
          maxWidth: 88,
          minHeight: 88,
          maxHeight: 88,
          child: Image.asset(
            'assets/planner/sample-meals.jpg',
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}
