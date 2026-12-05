typedef Json = Map<String, dynamic>;

const nutrientLabels = {
  'caloriesKcal': 'Energy (kcal)',
  'proteinGrams': 'Protein (g)',
  'carbohydrateGrams': 'Carbs (g)',
  'fatGrams': 'Fat (g)',
  'fiberGrams': 'Fiber (g)',
  'saturatedFatGrams': 'Saturated fat (g)',
  'sugarGrams': 'Sugar (g)',
  'sodiumMg': 'Sodium (mg)',
  'cholesterolMg': 'Cholesterol (mg)',
  'calciumMg': 'Calcium (mg)',
  'ironMg': 'Iron (mg)',
  'potassiumMg': 'Potassium (mg)',
  'magnesiumMg': 'Magnesium (mg)',
  'vitaminCMg': 'Vitamin C (mg)',
  'vitaminDMcg': 'Vitamin D (µg)',
  'waterGrams': 'Water (g)',
  'phosphorusMg': 'Phosphorus (mg)',
  'zincMg': 'Zinc (mg)',
  'copperMg': 'Copper (mg)',
  'seleniumMcg': 'Selenium (µg)',
  'manganeseMg': 'Manganese (mg)',
  'vitaminARaeMcg': 'Vitamin A (µg RAE)',
  'vitaminEMg': 'Vitamin E (mg)',
  'thiaminMg': 'Thiamin (mg)',
  'riboflavinMg': 'Riboflavin (mg)',
  'niacinMg': 'Niacin (mg)',
  'vitaminB6Mg': 'Vitamin B6 (mg)',
  'folateMcg': 'Total folate (µg)',
  'vitaminB12Mcg': 'Vitamin B12 (µg)',
  'cholineMg': 'Choline (mg)',
  'vitaminKMcg': 'Vitamin K (µg)',
};
const massUnits = {'g': 1.0, 'oz': 28.349523125, 'lb': 453.59237};
const volumeUnits = {
  'ml': 1.0,
  'fl oz': 29.5735295625,
  'cup': 236.5882365,
  'tbsp': 14.78676478125,
  'tsp': 4.92892159375,
};
List<String> unitsFor(Json food) => [
  'serving',
  if (food['gramsPerServing'] != null) ...massUnits.keys,
  if (food['mlPerServing'] != null) ...volumeUnits.keys,
];
double portions(Json food, double amount, String unit) {
  if (!amount.isFinite || amount <= 0 || amount > 1000000) {
    throw const FormatException('Enter a positive quantity up to 1,000,000.');
  }
  if (unit == 'serving') return amount;
  if (massUnits.containsKey(unit) && food['gramsPerServing'] != null) {
    return amount * massUnits[unit]! / food['gramsPerServing'];
  }
  if (volumeUnits.containsKey(unit) && food['mlPerServing'] != null) {
    return amount * volumeUnits[unit]! / food['mlPerServing'];
  }
  throw const FormatException(
    'This food needs a measured serving size for that unit.',
  );
}

double _round(num v) => (v * 1000).roundToDouble() / 1000;
Json scale(Json nutrients, double factor) => {
  for (final key in nutrientLabels.keys)
    key: nutrients[key] is num ? _round(nutrients[key] * factor) : null,
};
Json totals(Iterable<Json> rows) => {
  for (final key in nutrientLabels.keys)
    key: rows.any((r) => r[key] == null)
        ? null
        : _round(
            rows.fold<double>(0, (s, r) => s + (r[key] as num).toDouble()),
          ),
};
Json composite(Json food) {
  if (food['kind'] == 'food') return food;
  final ingredients = (food['ingredients'] as List).cast<Json>();
  final values = ingredients.map(
    (i) => scale(
      i['food']['nutrients'],
      portions(
        i['food'],
        (i['quantity']['amount'] as num).toDouble(),
        i['quantity']['unit'],
      ),
    ),
  );
  return {
    ...food,
    'estimated':
        food['estimated'] == true ||
        ingredients.any((i) => i['food']['estimated'] == true),
    'nutrients': scale(totals(values), 1 / (food['yieldServings'] as num)),
  };
}

Json snapshot(Json food) => {
  if (food['restaurant'] == true) 'mealOrigin': 'restaurant',
  for (final key in [
    'name',
    'portion',
    'gramsPerServing',
    'mealOrigin',
    'mlPerServing',
    'state',
    'source',
    'externalId',
    'verifiedAt',
    'estimated',
    'modified',
    'nutrients',
    'imageUrl',
  ])
    if (food.containsKey(key)) key: food[key],
};
String fmt(num? n) =>
    n == null ? '—' : n.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
String attribution(Json food) => switch (food['source']) {
  'usda' => 'USDA FoodData Central · CC0',
  'openfoodfacts' =>
    'Open Food Facts · ODbL${food['imageUrl'] != null ? ' · Photo CC BY-SA' : ''}',
  _ => 'Personal',
};
