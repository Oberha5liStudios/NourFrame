import 'package:drift/drift.dart' hide Column, Table;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:share_plus/share_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../database/app_database.dart';
import '../nutrition/food.dart';
import '../nutrition/screen.dart' show BrandMark, FoodThumbnail, leaf;
import '../providers.dart';
import '../services/push_service.dart' show pushAvailable;
import '../services/notification_service.dart';

part 'editor.dart';
part 'shopping.dart';
part 'sample.dart';

final weekMealsProvider =
    StreamProvider.family<List<LocalPlannedMeal>, DateTime>(
      (ref, day) => ref.watch(databaseProvider).plannerWeek(day),
    );
final plannerDocsProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.plannerDocuments).watch();
});
const _heading = TextStyle(
  fontWeight: FontWeight.w800,
  fontSize: 16,
  letterSpacing: -.4,
);
const _muted = Color(0xff66776e);
String _title(String s) =>
    s[0].toUpperCase() + s.substring(1).replaceAll('_', ' ');

class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({
    required this.onProfile,
    this.mealId,
    this.action,
    this.expectedRevision,
    this.showReminders = false,
    super.key,
  });
  final void Function(WidgetRef) onProfile;
  final String? mealId, action;
  final int? expectedRevision;
  final bool showReminders;
  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

Json? visibleMealPlan(List<Json> plans, String? selectedId) {
  final selected = plans.where((p) => p['id'] == selectedId).firstOrNull;
  if (selected != null) return selected;
  Json? newest;
  for (final p in plans.where((p) => p['status'] == 'published')) {
    final created = DateTime.tryParse(p['createdAt']?.toString() ?? '');
    final previous = DateTime.tryParse(newest?['createdAt']?.toString() ?? '');
    if (newest == null || previous == null || (created != null && created.isAfter(previous))) {
      newest = p;
    }
  }
  return newest ?? plans.firstOrNull;
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  DateTime day = DateUtils.dateOnly(DateTime.now());
  String? selectedList, selectedPlan, opened;
  AppDatabase get db => ref.read(databaseProvider);
  DateTime get monday => plannerMonday(day);
  void chooseList(String id) {
    if (mounted) setState(() => selectedList = id);
  }

  void choosePlan(String id) {
    if (mounted) setState(() => selectedPlan = id);
  }

  void chooseDay(DateTime d) {
    if (mounted) setState(() => day = d);
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> run(Future<void> Function() task) async {
    try {
      await task();
    } catch (e) {
      message(
        e is StateError
            ? e.message.toString()
            : 'Could not save this change. Refresh and try again.',
      );
    }
  }

  Future<void> refresh({bool report = true}) async {
    try {
      await ref.read(nutritionSyncProvider)(day);
      if (report) message('Planner synced');
    } catch (_) {
      if (report) message('Sync unavailable. Your local changes are saved.');
    }
  }

  void moveWeek(int n) {
    setState(() {
      day = DateTime(day.year, day.month, day.day + n * 7);
      selectedPlan = null;
      selectedList = null;
    });
    unawaited(refresh(report: false));
  }

  Future<void> openLinked() async {
    final id = widget.mealId, link = '$id/${widget.action}';
    if (id == null || link == opened) return;
    final m = await (db.select(
      db.localPlannedMeals,
    )..where((r) => r.id.equals(id))).getSingleOrNull();
    if (!mounted || m == null || opened == link) return;
    opened = link;
    setState(() {
      day = DateUtils.dateOnly(m.scheduledAt.toLocal());
      selectedPlan = m.mealPlanId;
    });
    if (widget.expectedRevision == m.revision &&
        m.published &&
        m.status == 'planned') {
      if (widget.action == 'eat') {
        await run(() async {
          await db.consumeMeal(m);
          await NotificationService.instance.cancelMeal(m.id);
          message('Added to your food diary');
        });
        return;
      }
      if (widget.action == 'snooze') {
        await run(() => NotificationService.instance.snooze(db, m));
        return;
      }
      if (widget.action == 'skip') {
        await run(() => db.editMeal(m, 'skip_planned_meal'));
        return;
      }
    }
    await mealSheet(m);
  }

  @override
  Widget build(BuildContext context) {
    final week = plannerDate(monday);
    final docs = ref.watch(plannerDocsProvider).value ?? [];
    final plans = docs
        .where(
          (d) =>
              d.kind == 'plan' &&
              d.week == week &&
              jsonDecode(d.document)['status'] != 'archived',
        )
        .map((d) => jsonDecode(d.document) as Json)
        .toList();
    final lists = docs
        .where((d) => d.kind == 'list' && d.week == week)
        .map((d) => jsonDecode(d.document) as Json)
        .toList();
    final plan = visibleMealPlan(plans, selectedPlan);
    final list =
        lists.where((p) => p['id'] == selectedList).firstOrNull ??
        lists.firstOrNull;
    final all = ref.watch(weekMealsProvider(monday)).value ?? [];
    final weekMeals = all
        .where((m) => plan == null || m.mealPlanId == plan['id'])
        .toList();
    final meals = weekMeals
        .where((m) => DateUtils.isSameDay(m.scheduledAt.toLocal(), day))
        .toList();
    final eaten = meals.where((m) => m.status == 'consumed').length;
    final nutrients = totals(
      meals.map((m) => jsonDecode(m.nutrientsJson) as Json),
    );
    final targets = ref.watch(targetsProvider).value;
    final items = (list?['items'] as List? ?? []).cast<Json>();
    if (widget.showReminders && opened != 'settings') {
      opened = 'settings';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) reminderSettings();
      });
    }
    if (widget.mealId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) openLinked();
      });
    }
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Row(
              children: [
                const Expanded(child: BrandMark()),
                IconButton(
                  tooltip: 'Reminder settings',
                  icon: const Icon(Icons.notifications_none_rounded),
                  onPressed: reminderSettings,
                ),
                IconButton.filledTonal(
                  tooltip: 'Profile',
                  onPressed: () => widget.onProfile(ref),
                  icon: const Icon(Icons.person_outline, size: 20),
                ),
              ],
            ),
            for (final conflict in docs.where((d) => d.kind == 'conflict'))
              TextButton.icon(
                onPressed: () async {
                  final record = jsonDecode(conflict.document);
                  final close = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Review sync conflict'),
                      content: SingleChildScrollView(
                        child: SelectableText(
                          'The server saved a different version. Your requested change is shown below.\n\n${const JsonEncoder.withIndent('  ').convert(record['request'])}',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Keep for review'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Accept server version'),
                        ),
                      ],
                    ),
                  );
                  if (close == true) {
                    await (db.delete(
                      db.plannerDocuments,
                    )..where((r) => r.id.equals(conflict.id))).go();
                  }
                },
                icon: const Icon(Icons.sync_problem),
                label: const Text('Review sync conflict'),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Planner',
                    style: TextStyle(
                      fontSize: 31,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.3,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Previous week',
                  onPressed: () => moveWeek(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  DateFormat('MMM yyyy').format(day),
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
                IconButton(
                  tooltip: 'Next week',
                  onPressed: () => moveWeek(1),
                  icon: const Icon(Icons.chevron_right),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Weekly plan options',
                  onSelected: (v) async {
                    if (v == 'replace' && plan != null) {
                      await replaceFuture(plan, plans);
                    }
                    if (v == 'copy') await copyWeek(plans);
                    if (v == 'publish' && plan != null) {
                      await run(() => db.publishPlan(plan['id']));
                    }
                    if (v == 'summary') await summary(weekMeals);
                    if (v == 'new') await editor(null, null);
                    if (v == 'history' && plan != null) await history(plan);
                    if (v == 'sync') await refresh();
                    if (v.startsWith('plan:')) {
                      setState(() => selectedPlan = v.substring(5));
                    }
                  },
                  itemBuilder: (_) => [
                    for (final p in plans)
                      PopupMenuItem(
                        value: 'plan:${p['id']}',
                        child: Text('${p['title']} · ${_title(p['status'])}'),
                      ),
                    const PopupMenuItem(
                      value: 'new',
                      child: Text('Start another plan'),
                    ),
                    if (plan?['status'] == 'draft')
                      const PopupMenuItem(
                        value: 'publish',
                        child: Text('Publish draft'),
                      ),
                    if (plan?['status'] == 'draft' &&
                        plans.any((p) => p['status'] == 'published'))
                      const PopupMenuItem(
                        value: 'replace',
                        child: Text('Replace upcoming meals'),
                      ),
                    const PopupMenuItem(
                      value: 'copy',
                      child: Text('Copy previous week'),
                    ),
                    const PopupMenuItem(
                      value: 'summary',
                      child: Text('Weekly nutrition'),
                    ),
                    if (plan != null)
                      const PopupMenuItem(
                        value: 'history',
                        child: Text('Revision history'),
                      ),
                    const PopupMenuItem(
                      value: 'sync',
                      child: Text('Sync planner'),
                    ),
                  ],
                ),
              ],
            ),
            const Text(
              'Meal, nutrition, and grocery planning',
              style: TextStyle(color: _muted),
            ),
            const SizedBox(height: 10),
            Row(
              children: List.generate(7, (i) {
                final d = DateTime(monday.year, monday.month, monday.day + i),
                    on = DateUtils.isSameDay(day, d);
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Semantics(
                      selected: on,
                      button: true,
                      label: DateFormat.yMMMMEEEEd().format(d),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => day = d),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: on ? leaf : Theme.of(context).cardColor,
                          ),
                          child: Column(
                            children: [
                              Text(
                                DateFormat.E().format(d),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: on ? Colors.white : _muted,
                                ),
                              ),
                              Text(
                                '${d.day}',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: on ? Colors.white : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 4,
                    child: _panel(
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox.square(
                            dimension: 64,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Positioned.fill(
                                  child: CircularProgressIndicator(
                                    value: meals.isEmpty
                                        ? 0
                                        : eaten / meals.length,
                                    strokeWidth: 6,
                                    backgroundColor: leaf.withValues(
                                      alpha: .12,
                                    ),
                                    color: leaf,
                                  ),
                                ),
                                Text(
                                  meals.isEmpty
                                      ? '—'
                                      : '${(100 * eaten / meals.length).round()}%',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Plan Adherence',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            '$eaten of ${meals.length} eaten',
                            style: const TextStyle(fontSize: 11, color: _muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 6,
                    child: _panel(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Daily Nutrition', style: _heading),
                          const SizedBox(height: 2),
                          Text(
                            '${fmt(nutrients['caloriesKcal'])} kcal planned',
                            style: const TextStyle(
                              fontSize: 12,
                              color: leaf,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          for (final (key, label, color) in [
                            ('proteinGrams', 'Protein', leaf),
                            (
                              'carbohydrateGrams',
                              'Carbs',
                              const Color(0xff578cae),
                            ),
                            ('fatGrams', 'Fat', const Color(0xff63a8a2)),
                          ])
                            _macro(
                              key,
                              label,
                              color,
                              nutrients,
                              targets == null
                                  ? {}
                                  : jsonDecode(targets.document),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.restaurant_menu, size: 19, color: leaf),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Meals for ${DateFormat('EEE, MMM d').format(day)}',
                          style: _heading,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Plan a meal',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => editor(null, plan),
                        icon: const Icon(Icons.add_circle_outline, color: leaf),
                      ),
                    ],
                  ),
                  if (plan?['status'] == 'draft')
                    TextButton.icon(
                      onPressed: () => run(() => db.publishPlan(plan!['id'])),
                      icon: const Icon(Icons.publish, size: 16),
                      label: const Text('Publish draft'),
                    ),
                  if (meals.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('No meals planned for this day.'),
                          TextButton(
                            onPressed: () => editor(null, plan),
                            child: const Text('Plan your first meal'),
                          ),
                          if (const bool.fromEnvironment('AUTH_DEV_BYPASS') &&
                              plans.isEmpty)
                            TextButton.icon(
                              icon: const Icon(Icons.visibility_outlined),
                              label: const Text('Try a sample day'),
                              onPressed: () => run(() async {
                                final (pid, lid) = await _sampleDay(
                                  db,
                                  day,
                                  NotificationService.instance.localTimeZone,
                                );
                                choosePlan(pid);
                                chooseList(lid);
                              }),
                            ),
                        ],
                      ),
                    ),
                  for (final (index, m) in meals.indexed)
                    InkWell(
                      onTap: () => mealSheet(m),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            SizedBox(
                              width: 18,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  if (meals.length > 1)
                                    Positioned(
                                      top: index == 0 ? 31 : 0,
                                      bottom: index == meals.length - 1
                                          ? 31
                                          : 0,
                                      child: Container(
                                        width: 2,
                                        color: leaf.withValues(alpha: .23),
                                      ),
                                    ),
                                  ColoredBox(
                                    color: Theme.of(context).cardColor,
                                    child: Icon(
                                      m.status == 'consumed'
                                          ? Icons.check_circle
                                          : m.status == 'skipped'
                                          ? Icons.remove_circle_outline
                                          : Icons.radio_button_unchecked,
                                      color: m.status == 'skipped'
                                          ? _muted
                                          : leaf,
                                      size: 17,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 7),
                            _MealThumbnail(m),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 5,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${DateFormat.jm().format(m.scheduledAt.toLocal())}  ·  ${_title(m.category)}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: leaf,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      m.name,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${fmt(jsonDecode(m.nutrientsJson)['caloriesKcal'])} kcal',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: _muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              size: 16,
                              color: _muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.shopping_cart_outlined,
                        color: leaf,
                        size: 20,
                      ),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text('Grocery List', style: _heading),
                      ),
                      TextButton(
                        onPressed: () => shopping(week, weekMeals),
                        child: const Text('View Full List'),
                      ),
                    ],
                  ),
                  Text(
                    list == null
                        ? 'No grocery list yet'
                        : '${items.length} items · ${list['title']}',
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                  if (list == null)
                    TextButton(
                      onPressed: () => makeList(week, weekMeals),
                      child: const Text('Generate from plan'),
                    ),
                  if (items.isNotEmpty)
                    LayoutBuilder(
                      builder: (_, c) => Wrap(
                        children: [
                          for (final i in items.take(6))
                            SizedBox(
                              width: c.maxWidth / 2,
                              child: InkWell(
                                onTap: () => run(
                                  () => db.groceryItem(
                                    list!['id'],
                                    'mark_grocery_item_purchased',
                                    {
                                      'id': i['id'],
                                      'purchased': i['purchased'] != true,
                                    },
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        i['purchased'] == true
                                            ? Icons.check_box
                                            : Icons.check_box_outline_blank,
                                        size: 16,
                                        color: leaf,
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          '${i['name']} · ${fmt(i['amount'])} ${i['unit']}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _panel(Widget child) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: child,
    ),
  );
  Widget _macro(String key, String label, Color color, Json n, Json targets) {
    final num? g = targets[key], v = n[key];
    final macrosKnown = [
      'carbohydrateGrams',
      'proteinGrams',
      'fatGrams',
    ].every((k) => n[k] is num);
    final energy = macrosKnown
        ? (n['proteinGrams'] + n['carbohydrateGrams']) * 4 + n['fatGrams'] * 9
        : 0;
    final ratio = v == null
        ? 0.0
        : g != null && g > 0
        ? v / g
        : energy > 0
        ? v * (key == 'fatGrams' ? 9 : 4) / energy
        : 0.0;
    final share = g == null && macrosKnown && energy > 0;

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: const TextStyle(fontSize: 11)),
              ),
              Text(
                share
                    ? '${fmt(v)} g · ${(100 * ratio).round()}%'
                    : g != null
                    ? '${fmt(v)} / ${fmt(g)} g'
                    : '${fmt(v)} g',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          LinearProgressIndicator(
            value: ratio.clamp(0, 1).toDouble(),
            semanticsLabel: share
                ? '$label share of macro energy'
                : '$label target progress',
            color: color,
            backgroundColor: color.withValues(alpha: .13),
            minHeight: 3,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      ),
    );
  }

  Future<void> summary(List<LocalPlannedMeal> meals) async {
    final n = scale(
      totals(meals.map((m) => jsonDecode(m.nutrientsJson) as Json)),
      1 / 7,
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Daily average this week'),
        content: Text(
          '${meals.length} planned meals over 7 days\n\n${fmt(n['caloriesKcal'])} kcal\n${fmt(n['proteinGrams'])} g protein\n${fmt(n['carbohydrateGrams'])} g carbs\n${fmt(n['fatGrams'])} g fat',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> history(Json plan) async {
    try {
      final result = await ref.read(apiProvider).planner('get_plan_revisions', {
        'id': plan['id'],
      });
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Revision history'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final r in result['revisions'])
                  ListTile(
                    title: Text('Revision ${r['revision']}'),
                    subtitle: Text(
                      '${r['snapshot']['meals'].length} meals · ${r['snapshot']['plan']['status']}',
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (_) {
      message('Connect to view synced revision history.');
    }
  }

  Future<void> replaceFuture(Json draft, List<Json> plans) async {
    final previous = await showDialog<Json>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Replace upcoming meals'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Publish ${draft['title']} and replace the unconsumed meals in the selected plan starting ${DateFormat.MMMd().format(day)}.',
            ),
          ),
          for (final p in plans.where((p) => p['status'] == 'published'))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, p),
              child: Text(p['title']),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (previous == null) return;
    try {
      await ref.read(nutritionSyncProvider)(day);
      await ref.read(apiProvider).planner('replace_future_meal_plan', {
        'id': draft['id'],
        'revision': draft['revision'],
        'previousPlanId': previous['id'],
        'previousRevision': previous['revision'],
        'from': plannerDate(day),
        'mutationId': plannerId(),
      });
      await refresh(report: false);
      message('Upcoming meals replaced');
    } catch (_) {
      message(
        'Check your connection and choose a cutoff before all meals in the draft.',
      );
    }
  }

  Future<void> copyWeek(List<Json> plans) async {
    final prev = DateTime(monday.year, monday.month, monday.day - 7);
    try {
      await ref.read(apiProvider).pullWeek(db, prev);
    } catch (_) {}
    final docs =
        await (db.select(db.plannerDocuments)..where(
              (r) => r.kind.equals('plan') & r.week.equals(plannerDate(prev)),
            ))
            .get();
    if (!mounted) return;
    if (docs.isEmpty) {
      message('No plan in the previous week.');
      return;
    }
    final source = await showDialog<PlannerDocument>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Copy previous plan'),
        children: [
          for (final p in docs)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, p),
              child: Text(jsonDecode(p.document)['title']),
            ),
        ],
      ),
    );
    if (source == null) return;
    final rows = await (db.select(
      db.localPlannedMeals,
    )..where((r) => r.mealPlanId.equals(source.id))).get();
    final id = plannerId(), week = plannerDate(monday);
    await run(
      () => db.transaction(() async {
        for (final m in rows) {
          final d = m.scheduledAt.toLocal();
          await db.addMeal(
            week,
            m.timeZone,
            {
              ...plannedInput(m),
              'id': plannerId(),
              'scheduledAt': DateTime(
                d.year,
                d.month,
                d.day + 7,
                d.hour,
                d.minute,
              ).toUtc().toIso8601String(),
            },
            planId: id,
            publish: false,
            title: jsonDecode(source.document)['title'],
          );
        }
      }),
    );
    if (mounted) setState(() => selectedPlan = id);
  }
}
