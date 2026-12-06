import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:dio/dio.dart';

import '../providers.dart';
import '../services/api_service.dart';
import '../database/app_database.dart';
import 'food.dart';
import 'forms.dart';
import 'diary_editor.dart';
import 'library.dart';

const leaf = Color(0xff408e54);

class FoodThumbnail extends StatelessWidget {
  const FoodThumbnail({this.url, super.key});
  final String? url;
  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: leaf.withValues(alpha: .12),
      child: const Center(
        child: Icon(Icons.restaurant_menu, color: leaf, size: 18),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: SizedBox(
        width: 44,
        height: 42,
        child: url == null
            ? fallback
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Transform.rotate(
        angle: .34,
        child: const Row(
          children: [
            Icon(Icons.eco_rounded, color: leaf, size: 20),
            Icon(Icons.eco_rounded, color: Color(0xff79bf87), size: 16),
          ],
        ),
      ),
      const SizedBox(width: 5),
      const Text(
        'Tamble',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 19,
          letterSpacing: -.7,
        ),
      ),
    ],
  );
}

class DaySummary extends ConsumerWidget {
  const DaySummary({required this.day, super.key});
  final DateTime day;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(diaryProvider(day));
    final t = ref.watch(targetsProvider).value;
    final target = t == null
        ? <String, dynamic>{}
        : jsonDecode(t.document) as Json;
    final intake = totals(
      (logs.value ?? []).map(
        (e) => jsonDecode(e.nutrientsSnapshotJson) as Json,
      ),
    );
    final kcal = intake['caloriesKcal'] as num?,
        goal = target['caloriesKcal'] as num?;
    double progress(num? n, num? g) =>
        n != null && g != null && g > 0 ? (n / g).clamp(0, 1).toDouble() : 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: CircularProgressIndicator(
                          value: progress(kcal, goal),
                          strokeWidth: 8,
                          color: leaf,
                          backgroundColor: leaf.withValues(alpha: .13),
                          strokeCap: StrokeCap.round,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.local_fire_department_outlined,
                              color: leaf,
                            ),
                            Text(
                              logs.hasValue ? fmt(kcal) : '—',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              goal == null
                                  ? 'kcal eaten'
                                  : '/ ${fmt(goal)} kcal',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              flex: 7,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Calorie summary',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  if (kcal != null && goal != null)
                    Text(
                      kcal <= goal
                          ? '${fmt(goal - kcal)} kcal remaining'
                          : '${fmt(kcal - goal)} kcal over target',
                      style: const TextStyle(color: leaf),
                    ),
                  for (final (key, label, color) in [
                    ('proteinGrams', 'Protein', leaf),
                    ('carbohydrateGrams', 'Carbs', const Color(0xff557fe2)),
                    ('fatGrams', 'Fat', const Color(0xff47aa9c)),
                    ('fiberGrams', 'Fiber', const Color(0xff80b967)),
                  ]) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                        Text(
                          '${fmt(intake[key])}${target[key] == null ? '' : ' / ${fmt(target[key])}'}${key == 'fiberGrams' && target['fiberMaxGrams'] != null ? '–${fmt(target['fiberMaxGrams'])}' : ''} g',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    LinearProgressIndicator(
                      value: progress(intake[key], target[key]),
                      color: color,
                      backgroundColor: color.withValues(alpha: .12),
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final _diaryConflicts = StreamProvider.family<List<PlannerDocument>, String>((ref, day) {
  final db = ref.watch(databaseProvider);
  return db.diaryConflicts(day).watch();
});

class NutritionScreen extends ConsumerStatefulWidget {
  const NutritionScreen({super.key});
  @override
  ConsumerState<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends ConsumerState<NutritionScreen> {
  DateTime day = DateUtils.dateOnly(DateTime.now());
  String status = '';
  bool syncing = false;
  Future<void> sync() async {
    if (syncing) return;
    setState(() {
      syncing = true;
      status = '';
    });
    try {
      await ref.read(nutritionSyncProvider)(day);
      if (mounted) setState(() => status = 'Synced');
    } on NutritionConflict {
      if (mounted) {
        setState(() {
          status = 'This item also changed on the server.';
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(
          () => status = e.response?.statusCode == 409
              ? 'Sync conflict. Local edits have been kept.'
              : 'Offline · changes saved on this phone',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => status = 'Sync unavailable · local entries retained');
      }
    } finally {
      if (mounted) setState(() => syncing = false);
    }
  }

  Future<void> resolveConflict() async {
    final c = ref.read(syncConflictProvider);
    if (c == null) return;
    final choice = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Choose the version to keep'),
        content: Text(
          c.foodId == null
              ? 'Your daily targets were edited on both devices.'
              : '${c.remote['food']['name']} was edited on both devices.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Use server version'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keep phone version'),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    await c.resolve(ref.read(databaseProvider), keepLocal: choice);
    if (mounted) {
      ref.read(syncConflictProvider.notifier).update(null);
      await sync();
    }
  }

  void openLibrary() async {
    final added = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => FoodLibrary(day: day)),
    );
    if (added == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Added to meal log')));
    }
  }

  Future<void> targets() async {
    final target = ref.read(targetsProvider).value;
    final doc = await Navigator.push<Json>(
      context,
      MaterialPageRoute(
        builder: (_) => FoodEditor(
          kind: 'food',
          library: const [],
          targets: true,
          existing: target == null ? null : jsonDecode(target.document),
        ),
      ),
    );
    if (doc != null && mounted) {
      await ref.read(databaseProvider).saveTargets(doc, target?.revision ?? 0);
    }
  }

  Future<void> add(Json f, DateTime date, {double initial = 1}) async {
    final portion = await choosePortion(context, f, initial: initial);
    if (portion == null || !mounted) return;
    final now = DateTime.now();
    await ref
        .read(databaseProvider)
        .logFood(
          f,
          portion.amount,
          portion.unit,
          DateTime(date.year, date.month, date.day, now.hour, now.minute),
        );
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Added to meal log')));
    }
  }

  Future<void> showLog(LocalFoodLog entry) async {
    final source = entry.sourceJson == null
        ? null
        : jsonDecode(entry.sourceJson!) as Json;
    final nutrients = jsonDecode(entry.nutrientsSnapshotJson) as Json;
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .72,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                entry.nameSnapshot,
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              Text('${fmt(entry.servings)} × ${entry.portionSnapshot}'),
              if (source != null)
                Text(
                  '${attribution(source)}${source['estimated'] == true ? ' · Estimated' : ''}',
                ),
              FilledButton.icon(onPressed: () => Navigator.pop(ctx, 'edit'),
                icon: const Icon(Icons.edit_outlined), label: const Text('Edit logged meal')),
              TextButton.icon(onPressed: () => Navigator.pop(ctx, 'remove'),
                icon: const Icon(Icons.delete_outline), label: const Text('Remove from log')),
              if (entry.note?.isNotEmpty == true) Text(entry.note!),
              for (final e in nutrientLabels.entries)
                ListTile(
                  dense: true,
                  title: Text(e.value),
                  trailing: Text(fmt(nutrients[e.key])),
                ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, 'repeat'),
                child: const Text('Repeat on this day'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'copy'),
                child: const Text('Copy to another date'),
              ),
            ],
          ),
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'edit' || action == 'remove') {
      Json? replacement;
      if (action == 'edit') {
        replacement = await showDialog<Json>(context: context, builder: (_) => DiaryEditor(entry));
        if (replacement == null) return;
      } else {
        final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Remove from meal log?'),
          content: Text(entry.plannedMealId == null
            ? 'Remove ${entry.nameSnapshot} from your diary and daily totals?'
            : 'Remove ${entry.nameSnapshot} from your diary and daily totals? The meal will be available in your planner again.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
          ],
        ));
        if (confirmed != true) return;
      }
      if (!mounted) return;
      try {
        await ref.read(databaseProvider).correctDiary(entry, replacement);
        if (!mounted) return;
        if (replacement != null) setState(() => day = DateUtils.dateOnly(DateTime.parse(replacement!['consumedAt']).toLocal()));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(replacement == null ? 'Removed from meal log' : 'Meal log updated')));
      } on StateError catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    }
    final date = action == 'copy' ? await pickDay() : day;
    if (date == null || !mounted) return;
    await add(
      source ??
          {
            'name': entry.nameSnapshot,
            'portion': 'Previously logged portion',
            'verifiedAt': entry.consumedAt.toUtc().toIso8601String(),
            'source': 'personal',
            'nutrients': nutrients,
          },
      date,
      initial: source == null ? 1 : entry.servings,
    );
  }

  Future<DateTime?> pickDay() => showDatePicker(
    context: context,
    initialDate: day,
    firstDate: DateTime(1900),
    lastDate: DateTime.now(),
  );
  @override
  Widget build(BuildContext context) {
    ref.watch(watchSyncDay(day));
    final conflict = ref.watch(syncConflictProvider);
    final logs = ref.watch(diaryProvider(day));
    final library = ref.watch(libraryProvider).value ?? [];
    final favorites = library
        .map((r) => jsonDecode(r.document) as Json)
        .where((f) => f['favorite'] == true)
        .toList();
    final pending = ref.watch(pendingProvider).value ?? 0;
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: sync,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Row(
              children: [
                const Expanded(child: BrandMark()),
                IconButton(
                  onPressed: openLibrary,
                  icon: const Icon(Icons.search),
                  tooltip: 'Food library',
                ),
                IconButton(
                  onPressed: targets,
                  icon: const Icon(Icons.tune_rounded),
                  tooltip: 'Daily targets',
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Nutrition',
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: 'Previous day',
                  onPressed: () => setState(
                    () => day = DateTime(day.year, day.month, day.day - 1),
                  ),
                  icon: const Icon(Icons.chevron_left),
                ),
                TextButton(
                  onPressed: () async {
                    final d = await pickDay();
                    if (d != null && mounted) setState(() => day = d);
                  },
                  child: Text(
                    DateUtils.isSameDay(day, DateTime.now())
                        ? 'Today'
                        : DateFormat.MMMd().format(day),
                  ),
                ),
                IconButton(
                  tooltip: 'Next day',
                  onPressed: DateUtils.isSameDay(day, DateTime.now())
                      ? null
                      : () => setState(
                          () =>
                              day = DateTime(day.year, day.month, day.day + 1),
                        ),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Text(DateFormat.yMMMEd().format(day)),
            const SizedBox(height: 8),
            DaySummary(day: day),
            if ((ref.watch(_diaryConflicts(plannerDate(day))).value ?? []).isNotEmpty)
              ListTile(title: const Text('A meal log entry changed on another device. Review the synced diary.'),
                trailing: TextButton(child: const Text('Dismiss'), onPressed: () async {
                  final db = ref.read(databaseProvider);
                  await db.dismissDiaryConflicts(plannerDate(day));
                })),

            const SizedBox(height: 6),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Section(icon: Icons.restaurant, title: 'Meal log'),
                    const Divider(),
                    logs.when(
                      loading: () => const LinearProgressIndicator(),
                      error: (_, _) => const Text('Diary unavailable'),
                      data: (rows) => rows.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Text('No food logged for this day.'),
                            )
                          : Column(
                              children: [
                                for (final row in rows)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    leading: FoodThumbnail(
                                      url: row.sourceJson == null
                                          ? null
                                          : jsonDecode(
                                              row.sourceJson!,
                                            )['imageUrl'],
                                    ),
                                    title: Text(row.nameSnapshot),
                                    subtitle: Text(
                                      '${DateFormat.jm().format(row.consumedAt.toLocal())} · ${fmt(row.servings)} × ${row.portionSnapshot}',
                                    ),
                                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                      Text('${fmt(jsonDecode(row.nutrientsSnapshotJson)['caloriesKcal'])} kcal'),
                                      const Icon(Icons.chevron_right, size: 18),
                                    ]),
                                    onTap: () => showLog(row),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: _Section(
                            icon: Icons.star_outline,
                            title: 'Quick add favorites',
                          ),
                        ),
                        TextButton(
                          onPressed: openLibrary,
                          child: const Text('Library'),
                        ),
                      ],
                    ),
                    if (favorites.isEmpty)
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Star a library food to add it here.'),
                      )
                    else
                      SizedBox(
                        height: 96,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final f in favorites)
                              SizedBox(
                                width: 115,
                                child: InkWell(
                                  onTap: () => add(f, day),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (f['imageUrl'] != null)
                                        SizedBox(
                                          height: 40,
                                          child: Image.network(
                                            f['imageUrl'],
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) =>
                                                const Icon(Icons.restaurant),
                                          ),
                                        )
                                      else
                                        const Icon(
                                          Icons.add_circle_outline,
                                          color: leaf,
                                        ),
                                      Text(
                                        f['name'],
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '${fmt(f['nutrients']['caloriesKcal'])} kcal',
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: openLibrary,
              icon: const Icon(Icons.add),
              label: const Text('Log food'),
            ),
            if (conflict != null)
              OutlinedButton(
                onPressed: resolveConflict,
                child: const Text('Resolve sync conflict'),
              ),
            if (pending > 0 || status.isNotEmpty)
              Text(
                [if (pending > 0) '$pending pending', if (status.isNotEmpty) status].join(' · '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title});
  final IconData icon;
  final String title;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: leaf, size: 19),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
    ],
  );
}
