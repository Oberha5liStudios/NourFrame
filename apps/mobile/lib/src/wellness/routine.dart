import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../health/data.dart';
import '../providers.dart';
import '../services/notification_service.dart';
import 'model.dart';
import 'sync.dart';

const forest = Color(0xff237a4d);

class Panel extends StatelessWidget {
  const Panel(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

Widget heading(String text) => Text(
  text,
  style: const TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -.35,
  ),
);
Future<bool> ask(
  BuildContext ctx,
  String title,
  String message,
  String action,
) async =>
    await showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
Future<void> perform(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is StateError
                ? e.message.toString()
                : 'Could not finish this action. Try again.',
          ),
        ),
      );
    }
  }
}

Future<void> addWater(WidgetRef ref, DateTime day, int ml) {
  final now = DateTime.now(),
      when = DateTime(
        day.year,
        day.month,
        day.day,
        now.hour,
        now.minute,
        now.second,
      );
  return ref.read(databaseProvider).saveWellness(
    'water',
    const Uuid().v4(),
    dateKey(day),
    {'ml': ml, 'at': when.toUtc().toIso8601String()},
  );
}

Future<void> logDose(WidgetRef ref, DailyDose d, String day, String? status) {
  final s = d.schedule, v = s.data;
  return ref
      .read(databaseProvider)
      .saveWellness(
        'dose',
        doseId(s.id, day, d.minute),
        day,
        status == null
            ? null
            : {
                'scheduleId': s.id,
                'minute': d.minute,
                'status': status,
                'name': v['name'],
                'dose': v['dose'],
                'unit': v['unit'],
              },
      );
}

class TodayRoutine extends ConsumerWidget {
  const TodayRoutine({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.watch(wellnessHistoryProvider),
        now = DateTime.now(),
        day = dateKey(now),
        due = h.doses(day);
    return Panel([
      Row(
        children: [
          Expanded(child: heading('Daily routine')),
          TextButton(
            onPressed: () => context.go('/health/routine'),
            child: const Text('View all'),
          ),
        ],
      ),
      Row(
        children: [
          const Icon(Icons.water_drop_outlined, color: Color(0xff326e95)),
          const SizedBox(width: 8),
          Expanded(child: Text('${h.waterTotal(day)} mL water')),
          TextButton(
            onPressed: () => perform(context, () => addWater(ref, now, 250)),
            child: const Text('+250 mL'),
          ),
        ],
      ),
      for (final d in due)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(d.schedule.data['name']),
          subtitle: Text(
            '${clockTime(d.minute)} · ${d.log?.data['status'] ?? 'Scheduled'}',
          ),
          value: d.log?.data['status'] == 'taken',
          onChanged: (v) => perform(
            context,
            () => logDose(ref, d, day, v == true ? 'taken' : null),
          ),
        ),
    ]);
  }
}

class RoutinePage extends ConsumerStatefulWidget {
  const RoutinePage({super.key});
  @override
  ConsumerState<RoutinePage> createState() => _RoutineState();
}

class _RoutineState extends ConsumerState<RoutinePage> {
  DateTime day = DateTime.now();
  @override
  Widget build(BuildContext context) {
    final history = ref.watch(wellnessHistoryProvider),
        rows = ref.watch(wellnessRowsProvider).value ?? [],
        db = ref.read(databaseProvider),
        key = dateKey(day),
        now = DateTime.now(),
        today = dateKey(now),
        water = history.water(key),
        total = history.waterTotal(key),
        target = history.goals['waterMl'] as int?,
        doses = history.doses(key);
    final week = [
      for (var n = 6; n >= 0; n--) DateTime(day.year, day.month, day.day - n),
    ];
    final opportunities = [
      for (final d in week)
        for (final slot in history.doses(dateKey(d)))
          if (dateKey(d) != today ||
              slot.minute <= now.hour * 60 + now.minute ||
              slot.log != null)
            slot,
    ];
    final taken = opportunities
        .where((d) => d.log?.data['status'] == 'taken')
        .length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily routine'),
        actions: [
          IconButton(
            tooltip: 'Sync routine',
            icon: const Icon(Icons.sync),
            onPressed: () =>
                perform(context, ref.read(wellnessSyncProvider).run),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous day',
                onPressed: () => setState(
                  () => day = DateTime(day.year, day.month, day.day - 1),
                ),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Center(child: Text(DateFormat.yMMMEd().format(day))),
              ),
              IconButton(
                tooltip: 'Next day',
                onPressed: key == today
                    ? null
                    : () => setState(
                        () => day = DateTime(day.year, day.month, day.day + 1),
                      ),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          Panel([
            Row(
              children: [
                const Icon(Icons.water_drop_outlined, color: Color(0xff326e95)),
                const SizedBox(width: 8),
                Expanded(child: heading('Water')),
                TextButton(
                  onPressed: () => editGoals(context, ref),
                  child: Text(target == null ? 'Set goal' : 'Edit goal'),
                ),
              ],
            ),
            Text(
              '$total mL',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (target != null) ...[
              Text('of $target mL daily target'),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: (total / target).clamp(0, 1)),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final ml in [250, 500])
                  OutlinedButton(
                    onPressed: () =>
                        perform(context, () => addWater(ref, day, ml)),
                    child: Text('+$ml mL'),
                  ),
                TextButton(
                  onPressed: () async {
                    final amount = await numericDialog(
                      context,
                      'Log water',
                      'Milliliters',
                      null,
                      1,
                      10000,
                    );
                    if (amount != null && context.mounted) {
                      await perform(context, () => addWater(ref, day, amount));
                    }
                  },
                  child: const Text('Custom'),
                ),
              ],
            ),
            if (water.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Water entries (${water.length})'),
                children: [
                  for (final w in water)
                    ListTile(
                      title: Text('${w.data['ml']} mL'),
                      subtitle: Text(
                        DateFormat.jm().format(
                          DateTime.parse(w.data['at']).toLocal(),
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove water entry',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (await ask(
                                context,
                                'Remove water entry?',
                                'Remove ${w.data['ml']} mL from this day.',
                                'Remove',
                              ) &&
                              context.mounted) {
                            await perform(
                              context,
                              () => db.saveWellness(
                                'water',
                                w.id,
                                key,
                                null,
                                expected: w.revision,
                              ),
                            );
                          }
                        },
                      ),
                    ),
                ],
              ),
          ]),
          Panel([
            Row(
              children: [
                Expanded(child: heading('Supplements')),
                IconButton(
                  tooltip: 'Add supplement',
                  icon: const Icon(Icons.add),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ScheduleForm()),
                  ),
                ),
              ],
            ),
            if (doses.isEmpty)
              const Text('No supplements scheduled for this day.'),
            for (final d in doses)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(d.schedule.data['name']),
                subtitle: Text(
                  '${compact(d.schedule.data['dose'])} ${d.schedule.data['unit']} · ${clockTime(d.minute)}',
                ),
                trailing: PopupMenuButton<String>(
                  tooltip:
                      'Update ${d.schedule.data['name']} at ${clockTime(d.minute)}',
                  onSelected: (s) => perform(
                    context,
                    () => logDose(ref, d, key, s == 'clear' ? null : s),
                  ),
                  itemBuilder: (_) => [
                    for (final s in ['taken', 'skipped', 'clear'])
                      PopupMenuItem(
                        value: s,
                        child: Text(
                          {
                            'taken': 'Taken',
                            'skipped': 'Skipped',
                            'clear': 'Clear status',
                          }[s]!,
                        ),
                      ),
                  ],
                  child: Chip(
                    label: Text(
                      {
                            'taken': 'Taken',
                            'skipped': 'Skipped',
                          }[d.log?.data['status']] ??
                          'Log dose',
                    ),
                  ),
                ),
              ),
            if (opportunities.isNotEmpty)
              Text(
                '$taken of ${opportunities.length} due doses taken in 7 days',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (history.kind('schedule').any((r) => r.data['through'] == null))
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Manage schedules'),
                children: [
                  for (final s
                      in history
                          .kind('schedule')
                          .where((r) => r.data['through'] == null))
                    ListTile(
                      title: Text(s.data['name']),
                      subtitle: Text(
                        (s.data['times'] as List)
                            .cast<int>()
                            .map(clockTime)
                            .join(' · '),
                      ),
                      trailing: TextButton(
                        onPressed: () async {
                          if (await ask(
                                context,
                                'End this schedule?',
                                'Reminders stop now. The checklist keeps today and earlier dates.',
                                'End schedule',
                              ) &&
                              context.mounted) {
                            await perform(
                              context,
                              () => db.saveWellness('schedule', s.id, s.day, {
                                ...s.data,
                                'through': today,
                                'reminders': false,
                              }, expected: s.revision),
                            );
                          }
                        },
                        child: const Text('End'),
                      ),
                    ),
                ],
              ),
          ]),
          for (final r in rows.where((r) => r.conflict != null))
            Panel([
              heading('Sync conflict'),
              Text('Another device changed this ${r.kind} entry for ${r.day}.'),
              Wrap(
                children: [
                  TextButton(
                    onPressed: () =>
                        perform(context, () => db.resolveWellness(r, false)),
                    child: const Text('Use server version'),
                  ),
                  TextButton(
                    onPressed: () =>
                        perform(context, () => db.resolveWellness(r, true)),
                    child: const Text('Keep mine'),
                  ),
                ],
              ),
            ]),
        ],
      ),
    );
  }
}

Future<int?> numericDialog(
  BuildContext context,
  String title,
  String label,
  int? current,
  int min,
  int max,
) async {
  String raw = current?.toString() ?? '', error = '';
  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: raw,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: label,
            errorText: error.isEmpty ? null : error,
          ),
          onChanged: (v) => raw = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final n = int.tryParse(raw.trim());
              if (n == null || n < min || n > max) {
                set(() => error = 'Enter $min–$max.');
                return;
              }
              Navigator.pop(c, n);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

Future<void> editGoals(
  BuildContext context,
  WidgetRef ref, {
  String field = 'waterMl',
}) async {
  final db = ref.read(databaseProvider),
      prev = await db.wellnessEntry(goalsId),
      goals = prev?.data ?? defaults;
  if (!context.mounted) return;
  final n = await numericDialog(
    context,
    {
      'waterMl': 'Water target',
      'steps': 'Daily step goal',
      'walkMinutes': 'Walking goal',
    }[field]!,
    {
      'waterMl': 'Milliliters per day',
      'steps': 'Steps per day',
      'walkMinutes': 'Minutes per walk',
    }[field]!,
    goals[field],
    1,
    {'waterMl': 20000, 'steps': 150000, 'walkMinutes': 1440}[field]!,
  );
  if (n != null && context.mounted) {
    await perform(
      context,
      () => db.saveWellness('goals', goalsId, dateKey(DateTime.now()), {
        ...goals,
        field: n,
      }, expected: prev?.revision ?? 0),
    );
  }
}

class ScheduleForm extends ConsumerStatefulWidget {
  const ScheduleForm({super.key});
  @override
  ConsumerState<ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends ConsumerState<ScheduleForm> {
  String name = '', amount = '', unit = '', error = '';
  final times = <int>{};
  bool reminders = false, busy = false;
  Future<void> save() async {
    final dose = double.tryParse(amount);
    if (name.trim().isEmpty ||
        unit.trim().isEmpty ||
        dose == null ||
        !dose.isFinite ||
        dose <= 0 ||
        dose > 1e7 ||
        times.isEmpty) {
      setState(() => error = 'Enter a name, dose, unit and at least one time.');
      return;
    }
    setState(() => busy = true);
    try {
      if (reminders) {
        final schedules = ref.read(wellnessHistoryProvider).kind('schedule');
        final slots = schedules
            .where(
              (r) => r.data['reminders'] == true && r.data['through'] == null,
            )
            .fold<int>(0, (n, r) => n + (r.data['times'] as List).length);
        if (slots + times.length > 40) {
          throw StateError(
            'This device supports up to 40 daily supplement reminders.',
          );
        }
        if (!await NotificationService.instance.requestPermission()) {
          throw StateError(
            'Allow notifications in settings, or save with reminders off.',
          );
        }
      }
      if (!mounted) return;
      await ref.read(databaseProvider).saveWellness(
        'schedule',
        const Uuid().v4(),
        dateKey(DateTime.now()),
        {
          'name': name.trim(),
          'dose': dose,
          'unit': unit.trim(),
          'times': times.toList()..sort(),
          'reminders': reminders,
          'through': null,
        },
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is StateError
              ? e.message.toString()
              : 'Could not save your schedule.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add supplement')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Panel([
          TextField(
            decoration: const InputDecoration(labelText: 'Supplement name'),
            maxLength: 100,
            onChanged: (v) => name = v,
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(labelText: 'Dose'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (v) => amount = v,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Unit',
                    hintText: 'mg, tablets…',
                  ),
                  maxLength: 32,
                  buildCounter: (
                    _, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) => null,
                  onChanged: (v) => unit = v,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          heading('Daily times'),
          Wrap(
            spacing: 6,
            children: [
              for (final t in times.toList()..sort())
                InputChip(
                  label: Text(clockTime(t)),
                  onDeleted: () => setState(() => times.remove(t)),
                ),
              ActionChip(
                label: const Text('Add time'),
                onPressed: times.length >= 8
                    ? null
                    : () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay.now(),
                        );
                        if (t != null) {
                          setState(() => times.add(t.hour * 60 + t.minute));
                        }
                      },
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Daily reminders'),
            value: reminders,
            onChanged: (v) => setState(() => reminders = v),
          ),
          if (error.isNotEmpty)
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          FilledButton(
            onPressed: busy ? null : save,
            child: const Text('Save schedule'),
          ),
        ]),
      ],
    ),
  );
}
