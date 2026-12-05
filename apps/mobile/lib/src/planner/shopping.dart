part of 'screen.dart';

Future<Json?> _itemDialog(
  BuildContext context,
  String label, {
  Json? initial,
  bool pantry = false,
  bool shopping = false,
}) async {
  String name = initial?['name'] ?? '',
      amount = fmt(initial?['amount'] ?? 1),
      unit = initial?['unit'] ?? 'each',
      department = initial?['department'] ?? 'Other',
      state = initial?['state'] ?? 'unspecified';
  bool uncertain = initial?['uncertain'] == true,
      staple = initial?['staple'] == true;
  String? expires = initial?['expiresOn'];
  final form = GlobalKey<FormState>();
  return showDialog<Json>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => AlertDialog(
        title: Text(label),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: name,
                  maxLength: 180,
                  decoration: const InputDecoration(
                    labelText: 'Ingredient name',
                    counterText: '',
                  ),
                  onChanged: (v) => name = v.trim(),
                  validator: (v) => name.isEmpty ? 'Enter a name' : null,
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: amount,
                        decoration: const InputDecoration(labelText: 'Amount'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (v) => amount = v,
                        validator: (v) {
                          final n = double.tryParse(amount);
                          return n == null ||
                                  !n.isFinite ||
                                  n <= 0 ||
                                  n > 1000000
                              ? 'Invalid amount'
                              : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: DropdownButtonFormField(
                        initialValue: unit,
                        isExpanded: true,
                        items: [
                          for (final u in [
                            'each',
                            'serving',
                            'g',
                            'kg',
                            'oz',
                            'lb',
                            'ml',
                            'l',
                            'fl oz',
                            'tsp',
                            'tbsp',
                            'cup',
                          ])
                            DropdownMenuItem(value: u, child: Text(u)),
                        ],
                        onChanged: (v) => update(() => unit = v!),
                      ),
                    ),
                  ],
                ),
                TextFormField(
                  initialValue: department,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: 'Department',
                    counterText: '',
                  ),
                  onChanged: (v) => department = v.trim(),
                ),
                DropdownButtonFormField(
                  initialValue: state,
                  decoration: const InputDecoration(
                    labelText: 'Ingredient state',
                  ),
                  items: [
                    for (final s in ['unspecified', 'raw', 'cooked'])
                      DropdownMenuItem(value: s, child: Text(_title(s))),
                  ],
                  onChanged: (v) => update(() => state = v!),
                ),
                if (shopping)
                  SwitchListTile(
                    title: const Text('Recurring staple'),
                    value: staple,
                    onChanged: (v) => update(() => staple = v),
                  ),
                if (pantry) ...[
                  CheckboxListTile(
                    title: const Text('Estimated amount'),
                    value: uncertain,
                    onChanged: (v) => update(() => uncertain = v == true),
                  ),
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate:
                            DateTime.tryParse(expires ?? '') ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (d != null) update(() => expires = plannerDate(d));
                    },
                    child: Text(expires ?? 'Set expiration date'),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(ctx, {
                  'id': initial?['id'] ?? plannerId(),
                  'name': name,
                  'amount': double.parse(amount),
                  'unit': unit,
                  'state': state,
                  'department': department.isEmpty ? 'Other' : department,
                  'excluded': false,
                  if (shopping) ...{
                    'staple': staple,
                    'purchased': initial?['purchased'] ?? false,
                  },
                  if (pantry) ...{'uncertain': uncertain, 'expiresOn': expires},
                });
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

List<Json> shoppingNeeds(
  List<LocalPlannedMeal> meals,
  List<Json> pantry,
  Set<String> confirmed,
  bool round,
  List<Json> staples,
) {
  final grouped = <String, Json>{};
  final factors = {...massUnits, 'kg': 1000.0, ...volumeUnits, 'l': 1000.0};
  (String, String, double) measure(Json i) {
    final u = i['unit'] as String;
    final unit = massUnits.containsKey(u) || u == 'kg'
        ? 'g'
        : volumeUnits.containsKey(u) || u == 'l'
        ? 'ml'
        : u;
    return (
      jsonEncode([
        (i['name'] as String).trim().toLowerCase(),
        i['state'] ?? 'unspecified',
        unit,
      ]),
      unit,
      (i['amount'] as num).toDouble() * (factors[u] ?? 1),
    );
  }

  for (final m in meals) {
    final d = jsonDecode(m.detailsJson);
    if (d['restaurant'] == true || m.status == 'skipped') continue;
    for (final i in (d['ingredients'] as List? ?? []).cast<Json>()) {
      if (i['excluded'] == true) continue;
      final (key, unit, amount) = measure(i);
      final row = grouped.putIfAbsent(
        key,
        () => {
          ...i,
          'id': plannerId(),
          'unit': unit,
          'amount': 0.0,
          'purchased': false,
          'staple': false,
        },
      );
      row['amount'] += amount * (d['household'] ?? 1);
    }
  }
  for (final i in pantry) {
    if (i['uncertain'] == true && !confirmed.contains(i['id']) ||
        i['expiresOn'] != null &&
            (i['expiresOn'] as String).compareTo(plannerDate(DateTime.now())) <
                0) {
      continue;
    }
    final (key, _, amount) = measure(i);
    final row = grouped[key];
    if (row != null) row['amount'] -= amount;
  }
  return [
    for (final i in grouped.values)
      if (i['amount'] > .0000001)
        {...i, if (round) 'purchaseAmount': (i['amount'] as num).ceil()},
    ...{
      for (final s in staples)
        '${s['name'].toLowerCase()}|${s['unit']}': {
          ...s,
          'id': plannerId(),
          'purchased': false,
        },
    }.values,
  ]..sort(
    (a, b) => ('${a['department']}${a['name']}').compareTo(
      '${b['department']}${b['name']}',
    ),
  );
}

extension _ShoppingActions on _PlannerScreenState {
  Future<void> makeList(String week, List<LocalPlannedMeal> meals) async {
    final pantry = ((await db.planDoc(pantryKey))?['items'] as List? ?? [])
        .cast<Json>();
    if (!mounted) return;
    var title = 'Weekly groceries', deduct = false, round = false;
    final confirmed = <String>{};
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('Generate grocery list'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: title,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'List name',
                    counterText: '',
                  ),
                  onChanged: (v) => title = v.trim(),
                ),
                SwitchListTile(
                  title: const Text('Round purchase quantities'),
                  value: round,
                  onChanged: (v) => update(() => round = v),
                ),
                SwitchListTile(
                  title: const Text('Deduct available pantry items'),
                  value: deduct,
                  onChanged: (v) => update(() => deduct = v),
                ),
                if (deduct)
                  for (final i in pantry.where((r) => r['uncertain'] == true))
                    CheckboxListTile(
                      title: Text('Use estimated ${i['name']}?'),
                      value: confirmed.contains(i['id']),
                      onChanged: (v) => update(() {
                        if (v == true) {
                          confirmed.add(i['id']);
                        } else {
                          confirmed.remove(i['id']);
                        }
                      }),
                    ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Generate'),
            ),
          ],
        ),
      ),
    );
    if (result != true) return;
    final docs = await (db.select(
      db.plannerDocuments,
    )..where((d) => d.kind.equals('list'))).get();
    final staples = docs
        .expand((d) => (jsonDecode(d.document)['items'] as List).cast<Json>())
        .where((i) => i['staple'] == true)
        .toList();
    await run(() async {
      final id = await db.createList(
        week,
        title.isEmpty ? 'Weekly groceries' : title,
        shoppingNeeds(meals, deduct ? pantry : [], confirmed, round, staples),
      );
      chooseList(id);
      message('Grocery list saved');
    });
  }

  Future<void> shopping(String week, List<LocalPlannedMeal> meals) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: .86,
        child: StatefulBuilder(
          builder: (ctx, update) => Consumer(
            builder: (ctx, ref, _) {
              final docs = ref.watch(plannerDocsProvider).value ?? [];
              final lists = docs
                  .where((d) => d.kind == 'list' && d.week == week)
                  .map((d) => jsonDecode(d.document) as Json)
                  .toList();
              final list =
                  lists.where((l) => l['id'] == selectedList).firstOrNull ??
                  lists.firstOrNull;
              final items = (list?['items'] as List? ?? []).cast<Json>();
              return ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Grocery lists', style: _heading),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  if (lists.isNotEmpty)
                    DropdownButton<String>(
                      isExpanded: true,
                      value: list!['id'],
                      items: [
                        for (final l in lists)
                          DropdownMenuItem(
                            value: l['id'] as String,
                            child: Text(l['title']),
                          ),
                      ],
                      onChanged: (v) {
                        chooseList(v!);
                        update(() {});
                      },
                    ),
                  Wrap(
                    children: [
                      TextButton.icon(
                        onPressed: () => makeList(week, meals),
                        icon: const Icon(Icons.playlist_add),
                        label: const Text('Generate list'),
                      ),
                      TextButton.icon(
                        onPressed: () => pantryScreen(),
                        icon: const Icon(Icons.kitchen_outlined),
                        label: const Text('Pantry'),
                      ),
                      if (list != null)
                        TextButton.icon(
                          onPressed: () => SharePlus.instance.share(
                            ShareParams(
                              text: [
                                list['title'],
                                for (final i in items)
                                  '${i['purchased'] == true ? '☑' : '☐'} ${i['name']} — ${fmt(i['purchaseAmount'] ?? i['amount'])} ${i['unit']}',
                              ].join('\n'),
                            ),
                          ),
                          icon: const Icon(Icons.share_outlined),
                          label: const Text('Share'),
                        ),
                    ],
                  ),
                  if (list == null)
                    const Text(
                      'Generate a list from your plan or start with manual items.',
                    ),
                  for (final group
                      in items
                          .map((i) => i['department'] as String? ?? 'Other')
                          .toSet()) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(group, style: _heading),
                    ),
                    for (final i in items.where(
                      (i) => (i['department'] ?? 'Other') == group,
                    ))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Checkbox(
                          value: i['purchased'] == true,
                          onChanged: (v) => run(
                            () => db.groceryItem(
                              list!['id'],
                              'mark_grocery_item_purchased',
                              {'id': i['id'], 'purchased': v == true},
                            ),
                          ),
                        ),
                        title: Text(i['name']),
                        subtitle: Text(
                          '${fmt(i['amount'])} ${i['unit']}${i['purchaseAmount'] == null ? '' : ' · Buy ${fmt(i['purchaseAmount'])}'}${i['staple'] == true ? ' · Staple' : ''}',
                        ),
                        onTap: () async {
                          final x = await _itemDialog(
                            ctx,
                            'Edit grocery item',
                            initial: i,
                            shopping: true,
                          );
                          if (x != null) {
                            await run(
                              () => db.groceryItem(
                                list!['id'],
                                'update_grocery_item',
                                x,
                              ),
                            );
                          }
                        },
                        trailing: IconButton(
                          tooltip: 'Remove item',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () => run(
                            () => db.groceryItem(
                              list!['id'],
                              'remove_grocery_item',
                              i,
                            ),
                          ),
                        ),
                      ),
                  ],
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      final i = await _itemDialog(
                        ctx,
                        'Add grocery item',
                        shopping: true,
                      );
                      if (i == null) return;
                      await run(() async {
                        if (list == null) {
                          chooseList(
                            await db.createList(week, 'Shopping list', [i]),
                          );
                        } else {
                          await db.groceryItem(
                            list['id'],
                            'add_grocery_item',
                            i,
                          );
                        }
                      });
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Add item'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> pantryScreen() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: .78,
        child: Consumer(
          builder: (ctx, ref, _) {
            final d = (ref.watch(plannerDocsProvider).value ?? [])
                .where((d) => d.id == pantryKey)
                .firstOrNull;
            final Json doc = d == null ? {} : jsonDecode(d.document);
            final items = (doc['items'] as List? ?? []).cast<Json>();
            Future<void> save(List<Json> next) =>
                run(() => db.savePantry(next, revision: doc['revision'] ?? 0));
            return ListView(
              padding: const EdgeInsets.all(18),
              children: [
                const Text('Pantry inventory', style: _heading),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text('Add ingredients you already have at home.'),
                  ),
                for (final i in items)
                  ListTile(
                    title: Text(i['name']),
                    subtitle: Text(
                      '${fmt(i['amount'])} ${i['unit']}${i['expiresOn'] == null ? '' : ' · Expires ${i['expiresOn']}'}',
                    ),
                    onTap: () async {
                      final x = await _itemDialog(
                        ctx,
                        'Edit pantry item',
                        initial: i,
                        pantry: true,
                      );
                      if (x != null) {
                        await save([
                          for (final r in items) r['id'] == x['id'] ? x : r,
                        ]);
                      }
                    },
                    trailing: IconButton(
                      tooltip: 'Remove from pantry',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () =>
                          save(items.where((r) => r['id'] != i['id']).toList()),
                    ),
                  ),
                FilledButton.tonalIcon(
                  onPressed: () async {
                    final i = await _itemDialog(
                      ctx,
                      'Add pantry item',
                      pantry: true,
                    );
                    if (i != null) await save([...items, i]);
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Add pantry item'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
