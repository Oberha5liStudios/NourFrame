part of 'screen.dart';

class _MealPreview extends StatelessWidget {
  const _MealPreview(this.meal);
  final LocalPlannedMeal meal;

  @override
  Widget build(BuildContext context) {
    final details = jsonDecode(meal.detailsJson) as Json;
    final restaurant = details['restaurant'] == true;
    final ingredients = (details['ingredients'] as List? ?? []).cast<Json>();
    final summary = restaurant
        ? [
            details['restaurantName'],
            details['orderInstructions'] ?? details['description'],
          ].nonNulls.join(' · ')
        : details['description'] ??
              ingredients.take(3).map((i) => i['name']).join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            summary.isEmpty ? meal.portionDescription : summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13),
          ),
          if (restaurant ||
              (details['instructions'] as String? ?? '').isNotEmpty)
            Text(
              restaurant ? 'View order' : 'View recipe',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: leaf,
                fontSize: 12,
              ),
            ),
        ],
      ),
    );
  }
}

class _MealGuide extends StatelessWidget {
  const _MealGuide(this.meal);
  final LocalPlannedMeal meal;

  @override
  Widget build(BuildContext context) {
    final d = jsonDecode(meal.detailsJson) as Json;
    final restaurant = d['restaurant'] == true;
    final ingredients = (d['ingredients'] as List? ?? []).cast<Json>();
    final steps = (d['instructions'] as String? ?? '')
        .split('\n')
        .map(
          (line) =>
              line.trim().replaceFirst(RegExp(r'^(?:\d+[.)]|[-•])\s+'), ''),
        )
        .where((line) => line.isNotEmpty);
    final timing = [
      if (d['prepMinutes'] != null) '${d['prepMinutes']} min prep',
      if (d['cookMinutes'] != null) '${d['cookMinutes']} min cooking',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          if ((d['description'] as String? ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(d['description']),
            ),
          if (restaurant) ...[
            Text(
              d['restaurantName'] == null
                  ? 'What to order'
                  : 'Order at ${d['restaurantName']}',
              style: _heading,
            ),
            const SizedBox(height: 6),
            Text(
              (d['orderInstructions'] as String? ?? '').isNotEmpty
                  ? d['orderInstructions']
                  : '${meal.name} · ${meal.portionDescription}',
            ),
          ] else ...[
            if (timing.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(timing.join(' · ')),
              ),
            if (ingredients.isNotEmpty) ...[
              const Text(
                'Ingredients for one planned portion',
                style: _heading,
              ),
              for (final i in ingredients)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${NumberFormat('0.######').format(i['amount'])} ${i['unit']}  ${i['name']}'
                    '${['raw', 'cooked'].contains(i['state']) ? ' (${i['state']})' : ''}',
                  ),
                ),
              const SizedBox(height: 12),
            ],
            const Text('How to make it', style: _heading),
            if (steps.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('No cooking instructions saved for this meal.'),
              ),
            for (final (index, step) in steps.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 30,
                      child: Text(
                        '${index + 1}.',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: leaf,
                        ),
                      ),
                    ),
                    Expanded(child: Text(step)),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
