import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../database/app_database.dart';
import 'food.dart';

Future<({double amount, String unit})?> choosePortion(
  BuildContext context,
  Json food, {
  double initial = 1,
}) {
  var amount = initial.toString();
  var unit = 'serving';
  return showDialog<({double amount, String unit})>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final n = double.tryParse(amount);
        final valid = n != null && n.isFinite && n > 0 && n <= 1000000;
        final nutrients = valid
            ? scale(food['nutrients'], portions(food, n, unit))
            : <String, dynamic>{};
        return AlertDialog(
          title: Text(food['name']),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${food['portion']} · ${attribution(food)}${food['estimated'] == true ? ' · Estimated' : ''}',
                ),
                const SizedBox(height: 14),
                TextFormField(
                  initialValue: amount,
                  decoration: const InputDecoration(labelText: 'Quantity'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (v) => set(() => amount = v),
                ),
                DropdownButtonFormField<String>(
                  initialValue: unit,
                  decoration: const InputDecoration(labelText: 'Unit'),
                  items: unitsFor(food)
                      .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                      .toList(),
                  onChanged: (v) => set(() => unit = v!),
                ),
                const SizedBox(height: 10),
                Text(
                  '${fmt(nutrients['caloriesKcal'])} kcal · ${fmt(nutrients['proteinGrams'])} g protein',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: valid
                  ? () => Navigator.pop(ctx, (amount: n, unit: unit))
                  : null,
              child: const Text('Confirm portion'),
            ),
          ],
        );
      },
    ),
  );
}

class FoodEditor extends StatefulWidget {
  const FoodEditor({
    required this.kind,
    required this.library,
    this.existing,
    this.targets = false,
    this.quick = false,
    super.key,
  });
  final String kind;
  final List<LibraryItem> library;
  final Json? existing;
  final bool targets, quick;
  @override
  State<FoodEditor> createState() => _FoodEditorState();
}

class _FoodEditorState extends State<FoodEditor> {
  final form = GlobalKey<FormState>();
  final fields = <String, String>{};
  final ingredients = <Json>[];
  late bool estimated, restaurant;
  bool homePrepared = false;
  late String state;
  bool get single => widget.kind == 'food';
  @override
  void initState() {
    super.initState();
    final f = widget.existing ?? {};
    for (final k in [
      'name',
      'portion',
      'gramsPerServing',
      'mlPerServing',
      'description',
      'instructions',
      'prepMinutes',
      'cookMinutes',
      'imageUrl',
      'yieldServings',
    ]) {
      fields[k] = f[k]?.toString() ?? '';
    }
    fields['tags'] = (f['tags'] as List? ?? []).join(', ');
    fields['portion'] = f['portion'] ?? '1 serving';
    fields['fiberMaxGrams'] = f['fiberMaxGrams']?.toString() ?? '';
    fields['yieldServings'] = f['yieldServings']?.toString() ?? '1';
    for (final k in nutrientLabels.keys) {
      fields[k] =
          (widget.targets ? f[k] : f['nutrients']?[k])?.toString() ?? '';
    }
    ingredients.addAll((f['ingredients'] as List? ?? []).cast<Json>());
    estimated = f['estimated'] == true;
    restaurant = f['restaurant'] == true;
    homePrepared = f['mealOrigin'] == 'home';
    state = f['state'] ?? 'unspecified';
  }

  Widget field(
    String key,
    String label, {
    bool numeric = false,
    bool positive = false,
    bool required = false,
    int lines = 1,
    int max = 180,
    bool integer = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        key: ValueKey(key),
        initialValue: fields[key],
        decoration: InputDecoration(labelText: label),
        keyboardType: numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        maxLines: lines,
        onChanged: (v) => fields[key] = v.trim(),
        validator: (raw) {
          final v = (raw ?? '').trim();
          if (v.isEmpty) return required ? 'Enter $label' : null;
          if (v.length > max) return 'Use up to $max characters';
          final n = double.tryParse(v);
          if (numeric &&
              (n == null ||
                  !n.isFinite ||
                  n < 0 ||
                  (positive && n == 0) ||
                  n > 1000000 ||
                  (integer && (int.tryParse(v) == null || n > 10080)))) {
            return 'Enter a valid ${positive ? 'positive ' : ''}number';
          }
          if (key == 'imageUrl' &&
              !(Uri.tryParse(v)?.isScheme('https') ?? false)) {
            return 'Use an HTTPS image URL';
          }
          if (key == 'tags' &&
              (v.split(',').length > 30 ||
                  v.split(',').any((s) => s.trim().length > 60))) {
            return 'Use up to 30 short tags';
          }
          return null;
        },
      ),
    );
  }

  Json get nutrients => {
    for (final k in nutrientLabels.keys) k: double.tryParse(fields[k] ?? ''),
  };
  Future<void> addIngredient() async {
    final item = await showModalBottomSheet<LibraryItem>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final i in widget.library)
              ListTile(
                title: Text(jsonDecode(i.document)['name']),
                onTap: () => Navigator.pop(ctx, i),
              ),
          ],
        ),
      ),
    );
    if (item == null || !mounted) return;
    final f = jsonDecode(item.document) as Json;
    final q = await choosePortion(context, f);
    if (q != null && mounted) {
      setState(
        () => ingredients.add({
          'food': snapshot(f),
          'quantity': {'amount': q.amount, 'unit': q.unit},
        }),
      );
    }
  }

  void save() {
    if (!(form.currentState?.validate() ?? false)) return;
    if (widget.targets) {
      final max = double.tryParse(fields['fiberMaxGrams'] ?? '');
      final min = nutrients['fiberGrams'] as double?;
      if (max != null && (min == null || max < min)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Set a fiber minimum no higher than the maximum.'),
          ),
        );
        return;
      }
      Navigator.pop(context, {...nutrients, 'fiberMaxGrams': max});
      return;
    }
    if (!single && ingredients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one ingredient.')),
      );
      return;
    }
    final old = widget.existing;
    Navigator.pop(
      context,
      composite({
        if (old?['externalId'] != null) 'externalId': old!['externalId'],
        'kind': widget.kind,
        'name': fields['name'],
        'portion': fields['portion'],
        'nutrients': nutrients,
        'gramsPerServing': double.tryParse(fields['gramsPerServing'] ?? ''),
        'mlPerServing': double.tryParse(fields['mlPerServing'] ?? ''),
        'source': old?['source'] ?? 'personal',
        'verifiedAt': DateTime.now().toUtc().toIso8601String(),
        'modified': old != null,
        'estimated': estimated,
        'favorite': old?['favorite'] == true,
        'restaurant': restaurant,
        if (restaurant || homePrepared)
          'mealOrigin': restaurant ? 'restaurant' : 'home',
        'state': state,
        'ingredients': ingredients,
        'yieldServings': double.parse(fields['yieldServings']!),
        'description': fields['description'],
        'instructions': fields['instructions'],
        'tags': fields['tags']!
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList(),
        if (fields['imageUrl']!.isNotEmpty) 'imageUrl': fields['imageUrl'],
        if (fields['prepMinutes']!.isNotEmpty)
          'prepMinutes': int.parse(fields['prepMinutes']!),
        if (fields['cookMinutes']!.isNotEmpty)
          'cookMinutes': int.parse(fields['cookMinutes']!),
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.targets
        ? 'Daily targets'
        : widget.quick
        ? 'Quick entry'
        : '${widget.existing == null ? 'New' : 'Edit'} ${widget.kind}';
    return Scaffold(
      appBar: AppBar(title: Text(label)),
      body: SafeArea(
        child: Form(
          key: form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.targets) ...[
                  field('name', 'Name', required: true),
                  field(
                    'portion',
                    'Serving description',
                    required: true,
                    max: 500,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: field(
                          'gramsPerServing',
                          'Grams / serving',
                          numeric: true,
                          positive: true,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: field(
                          'mlPerServing',
                          'ml / serving',
                          numeric: true,
                          positive: true,
                        ),
                      ),
                    ],
                  ),
                  if (!single) ...[
                    field(
                      'yieldServings',
                      'Servings in batch',
                      numeric: true,
                      positive: true,
                      required: true,
                    ),
                    for (final (index, i) in ingredients.indexed)
                      ListTile(
                        title: Text(i['food']['name']),
                        subtitle: Text(
                          '${fmt(i['quantity']['amount'])} ${i['quantity']['unit']} · ${i['food']['state'] ?? 'unspecified'}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () =>
                              setState(() => ingredients.removeAt(index)),
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed:
                          widget.library.isEmpty || ingredients.length >= 100
                          ? null
                          : addIngredient,
                      icon: const Icon(Icons.add),
                      label: Text(
                        widget.library.isEmpty
                            ? 'Save a food to add ingredients'
                            : 'Add ingredient',
                      ),
                    ),
                  ],
                ],
                if (single || widget.targets) ...[
                  Text(
                    widget.targets ? 'Daily amounts' : 'Nutrition per serving',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('Leave unknown amounts blank.'),
                  ),
                  for (final k in nutrientLabels.keys.take(5))
                    field(k, nutrientLabels[k]!, numeric: true),
                  if (widget.targets)
                    field(
                      'fiberMaxGrams',
                      'Fiber maximum (g, optional)',
                      numeric: true,
                    ),
                  ExpansionTile(
                    title: const Text('More nutrients'),
                    maintainState: true,
                    children: [
                      for (final k in nutrientLabels.keys.skip(5))
                        field(k, nutrientLabels[k]!, numeric: true),
                    ],
                  ),
                ],
                if (!widget.targets) ...[
                  DropdownButtonFormField<String>(
                    initialValue: state,
                    decoration: const InputDecoration(
                      labelText: 'Measurement state',
                    ),
                    items: ['unspecified', 'raw', 'cooked']
                        .map((x) => DropdownMenuItem(value: x, child: Text(x)))
                        .toList(),
                    onChanged: (v) => setState(() => state = v!),
                  ),
                  SwitchListTile(
                    title: const Text('Estimated nutrition'),
                    value: estimated,
                    onChanged: (v) => setState(() => estimated = v),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: restaurant
                        ? 'restaurant'
                        : homePrepared
                        ? 'home'
                        : 'unknown',
                    decoration: const InputDecoration(labelText: 'Meal source'),
                    items: const [
                      DropdownMenuItem(
                        value: 'unknown',
                        child: Text('Unspecified'),
                      ),
                      DropdownMenuItem(
                        value: 'restaurant',
                        child: Text('Restaurant'),
                      ),
                      DropdownMenuItem(
                        value: 'home',
                        child: Text('Home-prepared'),
                      ),
                    ],
                    onChanged: (v) => setState(() {
                      restaurant = v == 'restaurant';
                      homePrepared = v == 'home';
                    }),
                  ),
                  ExpansionTile(
                    title: const Text('Details'),
                    maintainState: true,
                    children: [
                      field('description', 'Description', max: 1000),
                      field('tags', 'Tags, separated by commas', max: 1400),
                      field('imageUrl', 'Image URL', max: 2000),
                      if (!single) ...[
                        field(
                          'instructions',
                          'Preparation and cooking instructions',
                          lines: 3,
                          max: 5000,
                        ),
                        field(
                          'prepMinutes',
                          'Prep minutes',
                          numeric: true,
                          integer: true,
                        ),
                        field(
                          'cookMinutes',
                          'Cook minutes',
                          numeric: true,
                          integer: true,
                        ),
                      ],
                    ],
                  ),
                ],
                FilledButton(
                  onPressed: save,
                  child: Text(widget.quick ? 'Choose portion' : 'Save'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
