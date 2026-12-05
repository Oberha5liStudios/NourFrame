import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../providers.dart';
import 'food.dart';
import 'forms.dart';

class FoodLibrary extends ConsumerStatefulWidget {
  const FoodLibrary({required this.day, super.key});
  final DateTime day;
  @override
  ConsumerState<FoodLibrary> createState() => _FoodLibraryState();
}

class _FoodLibraryState extends ConsumerState<FoodLibrary> {
  final search = TextEditingController();
  String filter = 'All', query = '', notice = '';
  List<Json> found = [];
  bool busy = false;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> lookup({bool barcode = false}) async {
    final term = search.text.trim();
    if (barcode && !RegExp(r'^(\d{8}|\d{12,14})$').hasMatch(term)) {
      setState(() => notice = 'Enter an 8, 12, 13, or 14 digit barcode.');
      return;
    }
    if (term.length < 2 || busy) return;
    setState(() {
      busy = true;
      notice = '';
      found = [];
    });
    try {
      final result = await ref.read(apiProvider).lookup(term, barcode: barcode);
      if (!mounted || term != search.text.trim()) return;
      setState(() {
        found = (result['foods'] as List).cast<Json>();
        notice = switch (result['status']) {
          'disabled' => 'USDA search needs a server API key.',
          'rate_limited' => 'Provider limit reached. Try again later.',
          'unavailable' => 'Food provider unavailable. Try a custom food.',
          _ => found.isEmpty ? 'No matching product found.' : '',
        };
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => notice = 'Online lookup is unavailable. Your library and quick entry work offline.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> scan() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const BarcodePage()),
    );
    if (code != null && mounted) {
      search.text = code;
      setState(() => query = code);
      await lookup(barcode: true);
    }
  }

  Future<void> edit(
    String kind, {
    LibraryItem? item,
    Json? food,
    bool quick = false,
  }) async {
    final library = ref.read(libraryProvider).value ?? [];
    if (item == null && food?['externalId'] != null) {
      for (final saved in library) {
        final existing = jsonDecode(saved.document);
        if (existing['source'] == food!['source'] &&
            existing['externalId'] == food['externalId']) {
          item = saved;
          food = existing as Json;
          break;
        }
      }
    }
    final doc = await Navigator.push<Json>(
      context,
      MaterialPageRoute(
        builder: (_) => FoodEditor(
          kind: kind,
          library: library,
          existing: food,
          quick: quick,
        ),
      ),
    );
    if (doc == null || !mounted) return;
    if (quick) {
      await log(doc);
      return;
    }
    try {
      await ref
          .read(databaseProvider)
          .saveFood(
            item?.id ??
                (doc['externalId'] == null
                    ? const Uuid().v4()
                    : const Uuid().v5(
                        Namespace.url.value,
                        jsonEncode([doc['source'], doc['externalId']]),
                      )),
            doc,
            item?.revision ?? 0,
          );
      if (mounted) {
        setState(() {
          filter = 'All';
          notice = 'Saved to your library.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => notice = 'The item changed. Reopen it and try again.');
      }
    }
  }

  Future<void> log(Json food) async {
    final quantity = await choosePortion(context, food);
    if (quantity == null || !mounted) return;
    final now = DateTime.now(), day = widget.day;
    await ref
        .read(databaseProvider)
        .logFood(
          food,
          quantity.amount,
          quantity.unit,
          DateTime(
            day.year,
            day.month,
            day.day,
            now.hour,
            now.minute,
            now.second,
          ),
        );
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> details(Json food, LibraryItem? row) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .78,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(food['name'], style: Theme.of(ctx).textTheme.headlineSmall),
              Text(
                '${food['portion']} · ${attribution(food)}${food['estimated'] == true ? ' · Estimated' : ''}',
              ),
              if (food['externalId'] != null)
                Text('Product ID ${food['externalId']}'),
              if (food['state'] != null && food['state'] != 'unspecified')
                Text(food['state']),
              if (food['description']?.isNotEmpty == true)
                Text(food['description']),
              for (final i in food['ingredients'] ?? [])
                Text(
                  '${fmt(i['quantity']['amount'])} ${i['quantity']['unit']} · ${i['food']['name']}',
                ),
              if (food['instructions']?.isNotEmpty == true)
                Text(food['instructions']),
              for (final e in nutrientLabels.entries)
                ListTile(
                  dense: true,
                  title: Text(e.value),
                  trailing: Text(fmt(food['nutrients'][e.key])),
                ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, 'log'),
                child: const Text('Log food'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'edit'),
                child: Text(row == null ? 'Save to library' : 'Edit'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'log') await log(food);
    if (action == 'edit') {
      await edit(food['kind'] ?? 'food', item: row, food: food);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider).value ?? [];
    final lower = query.toLowerCase();
    final recent = <String, Json>{};
    for (final entry in ref.watch(recentProvider).value ?? <LocalFoodLog>[]) {
      if (entry.sourceJson != null &&
          entry.nameSnapshot.toLowerCase().contains(lower)) {
        recent.putIfAbsent(
          entry.nameSnapshot,
          () => jsonDecode(entry.sourceJson!) as Json,
        );
      }
    }
    final matching = library.where((r) {
      final f = jsonDecode(r.document);
      return (filter == 'All' ||
              filter == 'Favorites' && f['favorite'] == true ||
              filter == f['kind']) &&
          (f['name'].toString().toLowerCase().contains(lower) ||
              f['externalId'] == query && query.isNotEmpty);
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Food library'),
        actions: [
          IconButton(
            tooltip: 'Scan barcode',
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: scan,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: search,
              decoration: const InputDecoration(
                labelText: 'Search foods or enter barcode',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() {
                query = v;
                found = [];
                notice = '';
              }),
              onSubmitted: (_) =>
                  lookup(barcode: RegExp(r'^\d+$').hasMatch(query)),
            ),
            Wrap(
              spacing: 6,
              children: [
                TextButton(
                  onPressed: busy || query.trim().length < 2
                      ? null
                      : () => lookup(
                          barcode: RegExp(r'^\d+$').hasMatch(query.trim()),
                        ),
                  child: const Text('Look up online'),
                ),
                TextButton(
                  onPressed: () => edit('food', quick: true),
                  child: const Text('Quick entry'),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Create food, recipe or meal',
                  onSelected: edit,
                  itemBuilder: (_) => ['food', 'recipe', 'meal']
                      .map(
                        (x) => PopupMenuItem(value: x, child: Text('New $x')),
                      )
                      .toList(),
                  child: const Chip(label: Text('Create +')),
                ),
              ],
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final k in [
                    'All',
                    'Favorites',
                    'Recent',
                    'food',
                    'recipe',
                    'meal',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          {
                                'food': 'Foods',
                                'recipe': 'Recipes',
                                'meal': 'Meals',
                              }[k] ??
                              k,
                        ),
                        selected: filter == k,
                        onSelected: (_) => setState(() => filter = k),
                      ),
                    ),
                ],
              ),
            ),
            if (busy) const LinearProgressIndicator(),
            if (notice.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(notice),
              ),
            for (final f in found)
              Card(
                child: ListTile(
                  title: Text(f['name']),
                  subtitle: Text('${attribution(f)} · ${f['portion']}'),
                  onTap: () => details(f, null),
                  trailing: IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    tooltip: 'Log portion',
                    onPressed: () => log(f),
                  ),
                ),
              ),
            if (filter == 'Recent')
              for (final f in recent.values)
                ListTile(
                  title: Text(f['name']),
                  subtitle: Text(f['portion']),
                  trailing: const Icon(Icons.add_circle_outline),
                  onTap: () => log(f),
                ),
            if (matching.isEmpty && (filter != 'Recent' || recent.isEmpty))
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('No matching foods in your library.'),
              ),
            for (final r in matching)
              Builder(
                builder: (_) {
                  final f = jsonDecode(r.document) as Json;
                  return Card(
                    child: ListTile(
                      leading: IconButton(
                        tooltip: 'Favorite',
                        icon: Icon(
                          f['favorite'] == true
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                        ),
                        onPressed: () => ref.read(databaseProvider).saveFood(
                          r.id,
                          {...f, 'favorite': f['favorite'] != true},
                          r.revision,
                        ),
                      ),
                      title: Text(f['name']),
                      subtitle: Text(
                        '${f['portion']} · ${fmt(f['nutrients']['caloriesKcal'])} kcal${f['estimated'] == true ? ' · Estimated' : ''}',
                      ),
                      onTap: () => details(f, r),
                      trailing: IconButton(
                        tooltip: 'Log portion',
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () => log(f),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class BarcodePage extends StatefulWidget {
  const BarcodePage({super.key});
  @override
  State<BarcodePage> createState() => _BarcodePageState();
}

class _BarcodePageState extends State<BarcodePage> {
  bool done = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan food barcode')),
    body: MobileScanner(
      errorBuilder: (ctx, error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Camera unavailable. Go back and enter the barcode in the search field.',
          ),
        ),
      ),
      onDetect: (capture) {
        if (done) return;
        for (final b in capture.barcodes) {
          final code = b.rawValue ?? '';
          if (RegExp(r'^(\d{8}|\d{12,14})$').hasMatch(code)) {
            done = true;
            Navigator.pop(context, code);
            return;
          }
        }
      },
    ),
  );
}
