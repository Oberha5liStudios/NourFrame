part of 'screen.dart';

extension _MealActions on _PlannerScreenState {
  Future<void> editor(LocalPlannedMeal? original, Json? plan) async {
    final library = ref.read(libraryProvider).value ?? [];
    final value = await showModalBottomSheet<Json>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _MealEditor(
        day: day,
        original: original,
        library: library,
        newPlan: plan == null && original == null,
      ),
    );
    if (value == null || !mounted) return;
    final meal = value['meal'] as Json;
    await run(() async {
      if (original == null) {
        final id = plan?['id'] ?? plannerId();
        await db.addMeal(
          plannerDate(monday),
          meal['timeZone'],
          meal,
          planId: id,
          publish: value['publish'],
          title: value['title'],
        );
        choosePlan(id);
      } else {
        await db.editMeal(original, 'replace_planned_meal', meal);
        chooseDay(
          DateUtils.dateOnly(DateTime.parse(meal['scheduledAt']).toLocal()),
        );
      }
      message(original == null ? 'Meal planned' : 'Meal updated');
    });
  }

  Future<void> mealSheet(LocalPlannedMeal m) async {
    final pending = m.status == 'planned',
        canEdit =
            pending &&
            plannerDate(m.scheduledAt).compareTo(plannerDate(DateTime.now())) >=
                0;
    final result = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_title(m.category)} · ${DateFormat.MMMd().add_jm().format(m.scheduledAt.toLocal())}',
              style: const TextStyle(color: leaf, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              m.name,
              style: Theme.of(ctx).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(m.portionDescription),
            const SizedBox(height: 8),
            Text(
              '${fmt(jsonDecode(m.nutrientsJson)['caloriesKcal'])} kcal · ${fmt(jsonDecode(m.nutrientsJson)['proteinGrams'])} g protein',
            ),
            if (!pending || !m.published)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(m.published ? _title(m.status) : 'Draft meal'),
              ),
            if (m.status == 'consumed')
              TextButton.icon(
                onPressed: () => Navigator.pop(ctx, 'undo'),
                icon: const Icon(Icons.undo),
                label: const Text('Undo food log'),
              ),
            if (pending && m.published) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, 'eat'),
                icon: const Icon(Icons.check),
                label: const Text('Mark as eaten'),
              ),
            ],
            if (pending && m.published)
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'portion'),
                child: const Text('Log a different portion'),
              ),
            _MealGuide(m),
            if (canEdit) ...[
              ListTile(
                leading: const Icon(Icons.swap_horiz),
                title: const Text('Edit, substitute or reschedule'),
                onTap: () => Navigator.pop(ctx, 'edit'),
              ),
              if (m.published)
                ListTile(
                  leading: const Icon(Icons.snooze),
                  title: const Text('Remind me in 15 minutes'),
                  onTap: () => Navigator.pop(ctx, 'snooze'),
                ),
              ListTile(
                leading: const Icon(Icons.skip_next_outlined),
                title: const Text('Skip meal'),
                onTap: () => Navigator.pop(ctx, 'skip'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Remove from plan'),
                onTap: () => Navigator.pop(ctx, 'remove'),
              ),
            ],
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    await run(() async {
      switch (result) {
        case 'portion':
          String text = '1';
          final count = await showDialog<double>(
            context: context,
            builder: (ctx) => StatefulBuilder(
              builder: (ctx, update) {
                final value = double.tryParse(text);
                return AlertDialog(
                  title: const Text('Portions eaten'),
                  content: TextFormField(
                    initialValue: text,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (v) => update(() => text = v),
                    decoration: InputDecoration(
                      helperText: m.portionDescription,
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed:
                          value != null &&
                              value.isFinite &&
                              value > 0 &&
                              value <= 100
                          ? () => Navigator.pop(ctx, value)
                          : null,
                      child: const Text('Log portion'),
                    ),
                  ],
                );
              },
            ),
          );
          if (count != null) {
            await db.consumeMeal(m, servings: count);
            await NotificationService.instance.cancelMeal(m.id);
            message('Portion added to your diary');
          }
        case 'undo':
          await db.undoConsumption(m);
          message('Food log corrected');
        case 'eat':
          await db.consumeMeal(m);
          await NotificationService.instance.cancelMeal(m.id);
          message('Added to your food diary');
        case 'edit':
          await editor(m, null);
        case 'skip':
          await db.editMeal(m, 'skip_planned_meal');
          await NotificationService.instance.cancelMeal(m.id);
        case 'remove':
          await db.editMeal(m, 'remove_planned_meal');
          await NotificationService.instance.cancelMeal(m.id);
        case 'snooze':
          await NotificationService.instance.snooze(db, m);
          message('Reminder moved by 15 minutes');
      }
    });
  }

  Future<void> reminderSettings() async {
    final saved = await db.planDoc('reminders') ?? {};
    if (!mounted) return;
    final routines = (saved['routines'] as List? ?? [])
        .cast<Json>()
        .map((r) => Json.of(r))
        .toList();
    var push = saved['push'] == true;
    var enabled = saved['enabled'] == true,
        private = saved['private'] != false,
        quiet = saved['quiet'] == true,
        preview = saved['nutrition'] != false;
    var start =
            saved['startMinute'] as int? ?? (saved['start'] as int? ?? 22) * 60,
        end = saved['endMinute'] as int? ?? (saved['end'] as int? ?? 7) * 60;
    TimeOfDay clock(int m) => TimeOfDay(hour: m ~/ 60, minute: m % 60);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('Meal reminders'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (Platform.isAndroid)
                  TextButton(
                    onPressed: () async {
                      final allowed = await NotificationService.instance
                          .requestPreciseAlarms();
                      message(
                        allowed
                            ? 'Precise alarm access enabled'
                            : 'Android will use flexible reminder timing',
                      );
                    },
                    child: const Text('Android alarm timing'),
                  ),
                if (pushAvailable)
                  SwitchListTile(
                    title: const Text('Sync plan updates by push'),
                    value: push,
                    onChanged: (v) => update(() => push = v),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Meal reminders'),
                  value: enabled,
                  onChanged: (v) => update(() => enabled = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Hide meal details'),
                  subtitle: const Text('Use a private lock-screen message'),
                  value: private,
                  onChanged: (v) => update(() => private = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include nutrition'),
                  value: preview,
                  onChanged: (v) => update(() => preview = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Quiet hours'),
                  value: quiet,
                  onChanged: (v) => update(() => quiet = v),
                ),
                for (final r in routines)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Checkbox(
                      value: r['enabled'] == true,
                      onChanged: (v) => update(() => r['enabled'] = v == true),
                    ),
                    title: Text(r['name']),
                    subtitle: Text(
                      TimeOfDay(
                        hour: r['hour'],
                        minute: r['minute'],
                      ).format(ctx),
                    ),
                    trailing: IconButton(
                      tooltip: 'Remove reminder',
                      icon: const Icon(Icons.close),
                      onPressed: () => update(() => routines.remove(r)),
                    ),
                  ),
                if (routines.length < 12)
                  TextButton.icon(
                    icon: const Icon(Icons.add_alarm),
                    label: const Text('Add a recurring reminder'),
                    onPressed: () async {
                      final r = await _routineEditor(ctx);
                      if (r != null) update(() => routines.add(r));
                    },
                  ),
                if (quiet)
                  Row(
                    children: [
                      for (final first in [true, false])
                        Expanded(
                          child: TextButton(
                            onPressed: () async {
                              final t = await showTimePicker(
                                context: ctx,
                                initialTime: clock(first ? start : end),
                              );
                              if (t != null) {
                                update(() {
                                  if (first) {
                                    start = t.hour * 60 + t.minute;
                                  } else {
                                    end = t.hour * 60 + t.minute;
                                  }
                                });
                              }
                            },
                            child: Text(
                              '${first ? 'From' : 'Until'} ${clock(first ? start : end).format(ctx)}',
                            ),
                          ),
                        ),
                    ],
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
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result != true) return;
    if ((enabled || routines.any((r) => r['enabled'] == true)) &&
        !await NotificationService.instance.requestPermission()) {
      message(
        'Allow notifications in Android or iOS settings to receive reminders.',
      );
      enabled = false;
      for (final r in routines) {
        r['enabled'] = false;
      }
    }
    await db.putDoc('reminders', 'preferences', '', {
      'enabled': enabled,
      'push': push,
      'routines': routines,
      'unregister': saved['push'] == true && !push,
      'private': private,
      'quiet': quiet,
      'startMinute': start,
      'endMinute': end,
      'nutrition': preview,
    });
    try {
      await ref.read(planPushProvider).refresh();
    } catch (_) {
      message('Push registration will retry when connected.');
    }
    await NotificationService.instance.reconcile(db);
  }
}

class _MealEditor extends StatefulWidget {
  const _MealEditor({
    required this.day,
    required this.library,
    required this.newPlan,
    this.original,
  });
  final DateTime day;
  final LocalPlannedMeal? original;
  final List<LibraryItem> library;
  final bool newPlan;
  @override
  State<_MealEditor> createState() => _MealEditorState();
}

class _MealEditorState extends State<_MealEditor> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      portion = TextEditingController(),
      house = TextEditingController(),
      description = TextEditingController(),
      instructions = TextEditingController(),
      venue = TextEditingController(),
      order = TextEditingController(),
      prep = TextEditingController(),
      cook = TextEditingController(),
      title = TextEditingController(text: 'Weekly meal plan'),
      servings = TextEditingController(text: '1');
  final nutrientFields = {
    for (final k in nutrientLabels.keys.take(5)) k: TextEditingController(),
  };
  late DateTime date;
  late TimeOfDay time;
  late String category, dayType;
  late bool restaurant;
  bool publish = true;
  List<Json> ingredients = [];
  Json? source;
  String? imageUrl, photoPreset;
  @override
  void initState() {
    super.initState();
    final m = widget.original, d = m?.scheduledAt.toLocal() ?? widget.day;
    date = DateUtils.dateOnly(d);
    time = m == null
        ? const TimeOfDay(hour: 12, minute: 0)
        : TimeOfDay.fromDateTime(d);
    category = m?.category ?? 'lunch';
    final detail = m == null
        ? <String, dynamic>{}
        : jsonDecode(m.detailsJson) as Json;
    description.text = detail['description'] ?? '';
    instructions.text = detail['instructions'] ?? '';
    venue.text = detail['restaurantName'] ?? '';
    order.text = detail['orderInstructions'] ?? '';
    prep.text = detail['prepMinutes']?.toString() ?? '';
    cook.text = detail['cookMinutes']?.toString() ?? '';
    house.text = fmt(detail['household'] ?? 1);
    dayType = detail['dayType'] ?? 'regular';
    restaurant = detail['restaurant'] == true;
    ingredients = (detail['ingredients'] as List? ?? []).cast<Json>().toList();
    imageUrl = detail['imageUrl'];
    photoPreset = detail['photoPreset'];
    name.text = m?.name ?? '';
    portion.text = m?.portionDescription ?? '1 serving';
    final n = m == null ? {} : jsonDecode(m.nutrientsJson);
    for (final e in nutrientFields.entries) {
      e.value.text = n[e.key] == null ? '' : fmt(n[e.key]);
    }
  }

  @override
  void dispose() {
    for (final c in [
      name,
      portion,
      house,
      title,
      servings,
      description,
      instructions,
      venue,
      order,
      prep,
      cook,
      ...nutrientFields.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void fromLibrary(Json f, double count) {
    if (!identical(source, f)) {
      description.text = f['description'] ?? '';
      instructions.text = f['instructions'] ?? '';
      prep.text = f['prepMinutes']?.toString() ?? '';
      cook.text = f['cookMinutes']?.toString() ?? '';
      photoPreset = null;
      venue.clear();
      order.clear();
    }
    source = f;
    name.text = f['name'];
    portion.text = '${fmt(count)} × ${f['portion']}';
    restaurant = f['restaurant'] == true;
    imageUrl = f['imageUrl'];
    final n = scale(f['nutrients'], count);
    for (final e in nutrientFields.entries) {
      e.value.text = n[e.key] == null ? '' : fmt(n[e.key]);
    }
    final raw = (f['ingredients'] as List? ?? []).cast<Json>();
    ingredients = raw.isEmpty
        ? [
            {
              'name': f['name'],
              'amount':
                  count * (f['gramsPerServing'] ?? f['mlPerServing'] ?? 1),
              'unit': f['gramsPerServing'] != null
                  ? 'g'
                  : f['mlPerServing'] != null
                  ? 'ml'
                  : 'serving',
              'state': f['state'] ?? 'unspecified',
              'department': 'Other',
            },
          ]
        : raw
              .map(
                (i) => <String, dynamic>{
                  'name': i['food']['name'],
                  'amount':
                      i['quantity']['amount'] *
                      count /
                      (f['yieldServings'] ?? 1),
                  'unit': i['quantity']['unit'],
                  'state': i['food']['state'] ?? 'unspecified',
                  'department': 'Other',
                },
              )
              .toList();
  }

  String? quantity(
    String? v, {
    bool optional = false,
    double max = 1000000,
    bool zero = false,
  }) {
    if (optional && (v ?? '').isEmpty) return null;
    final n = double.tryParse(v ?? '');
    return n == null || !n.isFinite || (zero ? n < 0 : n <= 0) || n > max
        ? 'Enter a valid amount'
        : null;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.original == null ? 'Plan a meal' : 'Edit planned meal',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (widget.library.isNotEmpty)
              DropdownButtonFormField<String>(
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Choose from your library',
                ),
                items: [
                  for (final f in widget.library)
                    DropdownMenuItem(
                      value: f.id,
                      child: Text(jsonDecode(f.document)['name']),
                    ),
                ],
                onChanged: (v) => setState(
                  () => fromLibrary(
                    jsonDecode(
                      widget.library.firstWhere((f) => f.id == v).document,
                    ),
                    double.tryParse(servings.text) ?? 1,
                  ),
                ),
              ),
            if (source != null)
              TextFormField(
                controller: servings,
                decoration: const InputDecoration(
                  labelText: 'Personal servings',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (v) => quantity(v, max: 100),
                onChanged: (v) {
                  final n = double.tryParse(v);
                  if (n != null && n > 0 && n <= 100) {
                    setState(() => fromLibrary(source!, n));
                  }
                },
              ),
            TextFormField(
              controller: name,
              maxLength: 180,
              decoration: const InputDecoration(
                labelText: 'Meal name',
                counterText: '',
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a meal name' : null,
            ),
            TextFormField(
              controller: portion,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Your portion',
                counterText: '',
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a portion' : null,
            ),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    icon: const Icon(Icons.event),
                    label: Text(DateFormat.MMMd().format(date)),
                    onPressed: () async {
                      final first = plannerMonday(widget.day);
                      final d = await showDatePicker(
                        context: context,
                        initialDate: date,
                        firstDate: first,
                        lastDate: DateTime(
                          first.year,
                          first.month,
                          first.day + 6,
                        ),
                      );
                      if (d != null) setState(() => date = d);
                    },
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    icon: const Icon(Icons.schedule),
                    label: Text(time.format(context)),
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: context,
                        initialTime: time,
                      );
                      if (t != null) setState(() => time = t);
                    },
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField(
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Meal type'),
                    isExpanded: true,
                    items: [
                      for (final v in [
                        'breakfast',
                        'lunch',
                        'dinner',
                        'snack',
                        'pre_workout',
                        'post_workout',
                      ])
                        DropdownMenuItem(value: v, child: Text(_title(v))),
                    ],
                    onChanged: (v) => setState(() => category = v!),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField(
                    initialValue: dayType,
                    decoration: const InputDecoration(labelText: 'Day type'),
                    items: [
                      for (final v in ['regular', 'training', 'rest'])
                        DropdownMenuItem(value: v, child: Text(_title(v))),
                    ],
                    onChanged: (v) => setState(() => dayType = v!),
                  ),
                ),
              ],
            ),
            ExpansionTile(
              title: const Text('Personal nutrition'),
              subtitle: Text(
                '${nutrientFields.values.first.text.isEmpty ? '—' : nutrientFields.values.first.text} kcal',
              ),
              children: [
                for (final e in nutrientFields.entries)
                  TextFormField(
                    controller: e.value,
                    decoration: InputDecoration(
                      labelText: nutrientLabels[e.key],
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) => quantity(v, optional: true, zero: true),
                  ),
              ],
            ),
            SwitchListTile(
              title: const Text('Restaurant meal'),
              value: restaurant,
              onChanged: (v) => setState(() => restaurant = v),
            ),
            TextFormField(
              controller: description,
              maxLength: 1000,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Meal description',
                counterText: '',
              ),
            ),
            if (restaurant) ...[
              TextFormField(
                controller: venue,
                maxLength: 180,
                decoration: const InputDecoration(
                  labelText: 'Restaurant name',
                  counterText: '',
                ),
              ),
              TextFormField(
                controller: order,
                maxLength: 1000,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'What to order',
                  hintText: 'Item, size, sides, sauces or substitutions',
                  counterText: '',
                ),
              ),
            ] else ...[
              TextFormField(
                controller: instructions,
                maxLength: 5000,
                minLines: 3,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'Cooking instructions',
                  helperText: 'One step per line',
                  counterText: '',
                ),
              ),
              Row(
                children: [
                  for (final (label, controller) in [
                    ('Prep (min)', prep),
                    ('Cook (min)', cook),
                  ])
                    Expanded(
                      child: TextFormField(
                        controller: controller,
                        decoration: InputDecoration(labelText: label),
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final minutes = int.tryParse(v.trim());
                          return minutes == null ||
                                  minutes < 0 ||
                                  minutes > 10080
                              ? 'Enter 0–10080 minutes'
                              : null;
                        },
                      ),
                    ),
                ],
              ),
            ],
            if (!restaurant)
              ExpansionTile(
                title: const Text('Recipe ingredients and groceries'),
                subtitle: Text(
                  '${ingredients.where((i) => i['excluded'] != true).length} ingredients',
                ),
                children: [
                  TextFormField(
                    controller: house,
                    decoration: const InputDecoration(
                      labelText: 'Household portions to cook',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) => quantity(v, max: 100),
                  ),
                  for (final i in ingredients)
                    CheckboxListTile(
                      value: i['excluded'] != true,
                      onChanged: (v) =>
                          setState(() => i['excluded'] = v != true),
                      title: Text(i['name']),
                      subtitle: Text('${fmt(i['amount'])} ${i['unit']}'),
                    ),
                  TextButton.icon(
                    onPressed: () async {
                      final i = await _itemDialog(context, 'Add ingredient');
                      if (i != null) setState(() => ingredients.add(i));
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Add ingredient'),
                  ),
                ],
              ),
            if (widget.newPlan) ...[
              TextFormField(
                controller: title,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Plan title',
                  counterText: '',
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Enter a plan title' : null,
              ),
              SwitchListTile(
                title: const Text('Publish plan'),
                subtitle: const Text('Published meals appear on Today'),
                value: publish,
                onChanged: (v) => setState(() => publish = v),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  if (!form.currentState!.validate()) return;
                  final when = DateTime(
                    date.year,
                    date.month,
                    date.day,
                    time.hour,
                    time.minute,
                  );
                  final Json n = source != null
                      ? scale(source!['nutrients'], double.parse(servings.text))
                      : widget.original == null
                      ? {}
                      : jsonDecode(widget.original!.nutrientsJson);
                  for (final e in nutrientFields.entries) {
                    n[e.key] = double.tryParse(e.value.text);
                  }
                  Navigator.pop(context, {
                    'title': title.text.trim(),
                    'publish': publish,
                    'meal': {
                      'id': widget.original?.id ?? plannerId(),
                      'scheduledAt': when.toUtc().toIso8601String(),
                      'timeZone': NotificationService.instance.localTimeZone,
                      'category': category,
                      'name': name.text.trim(),
                      'portionDescription': portion.text.trim(),
                      'nutrients': n,
                      'details': {
                        'photoPreset': ?photoPreset,
                        if (description.text.trim().isNotEmpty)
                          'description': description.text.trim(),
                        if (restaurant && venue.text.trim().isNotEmpty)
                          'restaurantName': venue.text.trim(),
                        if (restaurant && order.text.trim().isNotEmpty)
                          'orderInstructions': order.text.trim(),
                        if (!restaurant && instructions.text.trim().isNotEmpty)
                          'instructions': instructions.text.trim(),
                        if (!restaurant && prep.text.trim().isNotEmpty)
                          'prepMinutes': int.parse(prep.text.trim()),
                        if (!restaurant && cook.text.trim().isNotEmpty)
                          'cookMinutes': int.parse(cook.text.trim()),
                        'household':
                            restaurant && quantity(house.text, max: 100) != null
                            ? 1
                            : double.parse(house.text),
                        'dayType': dayType,
                        'restaurant': restaurant,
                        'imageUrl': ?imageUrl,
                        'ingredients': ingredients,
                      },
                    },
                  });
                },
                child: const Text('Save planned meal'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<Json?> _routineEditor(BuildContext context) async {
  const types = [
    'Morning weigh-in',
    'Water intake',
    'Supplement',
    'Workout',
    'Weekly check-in',
    'Grocery shopping',
    'Meal preparation',
    'Custom',
  ];
  var type = types.first,
      label = '',
      time = const TimeOfDay(hour: 8, minute: 0),
      weekday = 0;
  return showDialog<Json>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => AlertDialog(
        title: const Text('Add a reminder'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField(
                isExpanded: true,
                initialValue: type,
                items: [
                  for (final t in types)
                    DropdownMenuItem(value: t, child: Text(t)),
                ],
                onChanged: (v) => update(() => type = v!),
              ),
              if (type == 'Custom')
                TextField(
                  maxLength: 100,
                  decoration: const InputDecoration(labelText: 'Reminder name'),
                  onChanged: (v) => update(() => label = v.trim()),
                ),
              TextButton.icon(
                icon: const Icon(Icons.schedule),
                onPressed: () async {
                  final t = await showTimePicker(
                    context: ctx,
                    initialTime: time,
                  );
                  if (t != null) update(() => time = t);
                },
                label: Text(time.format(ctx)),
              ),
              DropdownButtonFormField(
                initialValue: weekday,
                decoration: const InputDecoration(labelText: 'Repeat'),
                items: [
                  for (var n = 0; n <= 7; n++)
                    DropdownMenuItem(
                      value: n,
                      child: Text(
                        n == 0
                            ? 'Every day'
                            : 'Every ${DateFormat.EEEE().format(DateTime(2024, 1, n))}',
                      ),
                    ),
                ],
                onChanged: (v) => update(() => weekday = v!),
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
            onPressed: type == 'Custom' && label.isEmpty
                ? null
                : () => Navigator.pop(ctx, {
                    'id': plannerId(),
                    'name': type == 'Custom' ? label : type,
                    'hour': time.hour,
                    'minute': time.minute,
                    'weekday': weekday,
                    'enabled': true,
                    'route': type == 'Morning weigh-in'
                        ? '/today'
                        : type == 'Weekly check-in'
                        ? '/progress'
                        : '/planner',
                  }),
            child: const Text('Add'),
          ),
        ],
      ),
    ),
  );
}
