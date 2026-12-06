import '../branding.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../database/app_database.dart';
import '../providers.dart';
import 'model.dart';
import 'route_map.dart';
import 'routine.dart';
import 'sync.dart';
import 'walk.dart';

class WalkPage extends ConsumerStatefulWidget {
  const WalkPage({required this.onProfile, super.key});
  final void Function(WidgetRef) onProfile;
  @override
  ConsumerState<WalkPage> createState() => _WalkPageState();
}

class _WalkPageState extends ConsumerState<WalkPage> {
  bool busy = false;
  int period = 7;
  Future<void> act(Future<void> Function() f) async {
    if (busy) return;
    setState(() => busy = true);
    await perform(context, f);
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final recorder = ref.watch(recorderProvider),
        history = ref.watch(wellnessHistoryProvider);
    final weights = [...ref.watch(progressWeightsProvider).value ?? []]
      ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));
    final weight = weights
        .where((w) => !w.measuredAt.isAfter(DateTime.now()))
        .lastOrNull;
    return SafeArea(
      child: ListenableBuilder(
        listenable: recorder,
        child: WalkSummary(
          period: period,
          onPeriodChanged: (value) => setState(() => period = value),
        ),
        builder: (ctx, summary) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 5, 16, 24),
          children: [
            BrandProfileHeader(onProfile: () => widget.onProfile(ref)),
            Text(
              'Walks',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 14),
            Panel([
              Row(
                children: [
                  const Icon(Icons.directions_walk, color: forest),
                  const SizedBox(width: 8),
                  Expanded(
                    child: heading(
                      recorder.running
                          ? 'Recording walk'
                          : recorder.hasWalk
                          ? 'Walk paused'
                          : 'GPS walk',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (!recorder.hasWalk) ...[
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () => act(() async {
                          if (await ask(
                            context,
                            'Record a walk?',
                            'Tamble uses precise location during this walk, including with the screen locked. Pausing or finishing stops tracking. Route points stay on this phone unless you choose to back them up.',
                            'Start walk',
                          )) {
                            await recorder.start();
                          }
                        }),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Start walk'),
                ),
              ] else ...[
                WalkMap(portableRoute(recorder.points)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 24,
                  runSpacing: 10,
                  children: [
                    stat('Active time', elapsed(recorder.activeMs)),
                    stat('Distance', distance(recorder.meters)),
                    stat(
                      'Current pace',
                      recorder.currentSpeed == null
                          ? '—'
                          : pace(
                              1000,
                              (1000000 / recorder.currentSpeed!).round(),
                            ),
                    ),
                    stat(
                      'Average pace',
                      pace(recorder.meters, recorder.activeMs),
                    ),
                    stat(
                      'Elevation',
                      recorder.points.lastOrNull?.altitude == null
                          ? '—'
                          : '${recorder.points.last.altitude!.round()} m',
                    ),
                  ],
                ),
                if (recorder.points.isEmpty && recorder.running)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text('Waiting for a precise GPS fix…'),
                  ),
                if (recorder.problem != null) Text(recorder.problem!),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: busy
                            ? null
                            : () => act(
                                recorder.running
                                    ? recorder.pause
                                    : recorder.resume,
                              ),
                        child: Text(recorder.running ? 'Pause' : 'Resume'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: busy
                            ? null
                            : () => act(() async {
                                if (await ask(
                                  context,
                                  'Finish walk?',
                                  'Save this session to your walking history.',
                                  'Save walk',
                                )) {
                                  await recorder.finish(weight?.kilograms);
                                }
                              }),
                        child: const Text('Finish'),
                      ),
                    ),
                  ],
                ),
              ],
            ]),
            summary!,
            Panel([
              heading('Walk history'),
              if (history.walks.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Your finished walks will appear here.'),
                ),
              for (final w in history.walks)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.route_outlined, color: forest),
                  title: Text(
                    DateFormat.MMMd().add_jm().format(
                      DateTime.parse(w.data['start']).toLocal(),
                    ),
                  ),
                  subtitle: Text(
                    '${distance(w.data['meters'])} · ${elapsed(w.data['activeMs'])}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => WalkDetail(w.id)),
                  ),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}

class WalkSummary extends ConsumerWidget {
  const WalkSummary({
    super.key,
    required this.period,
    required this.onPeriodChanged,
  });

  final int period;
  final ValueChanged<int> onPeriodChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(wellnessHistoryProvider);
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day - period + 1);
    final current = WalkPeriod(history, now, period);
    final previous = WalkPeriod(
      history,
      DateTime(now.year, now.month, now.day - period),
      period,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 7, label: Text('7 days')),
            ButtonSegment(value: 28, label: Text('28 days')),
          ],
          selected: {period},
          onSelectionChanged: (v) => onPeriodChanged(v.first),
        ),
        const SizedBox(height: 12),
        Panel([
          heading('Walking summary'),
          Text(
            '${DateFormat.MMMd().format(first)} – ${DateFormat.MMMd().format(now)}',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 20,
            runSpacing: 10,
            children: [
              stat('Walks', '${current.count}'),
              stat('Distance', distance(current.meters)),
              stat('Active time', elapsed(current.activeMs)),
              stat('Average pace', pace(current.meters, current.activeMs)),
            ],
          ),
          const Divider(),
          Text(
            'Previous $period days · ${previous.count} walks · ${distance(previous.meters)}',
          ),
          TextButton(
            onPressed: () => editGoals(context, ref, field: 'walkMinutes'),
            child: Text('Walking goal · ${history.goals['walkMinutes']} min'),
          ),
        ]),
      ],
    );
  }
}

Widget stat(String label, String value) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Text(label, style: const TextStyle(fontSize: 12, color: Color(0xff52655d))),
    Text(
      value,
      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
    ),
  ],
);
final _fixesProvider = StreamProvider.autoDispose.family<List<WalkFix>, String>(
  (ref, id) {
    final db = ref.watch(databaseProvider);
    return (db.select(db.walkFixes)..where((r) => r.walkId.equals(id))).watch();
  },
);

class WalkDetail extends ConsumerWidget {
  const WalkDetail(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider),
        w = ref
            .watch(wellnessHistoryProvider)
            .walks
            .where((r) => r.id == id)
            .firstOrNull;
    if (w == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Walk')),
        body: const Center(child: Text('Walk removed.')),
      );
    }
    final v = w.data,
        fixes = [...ref.watch(_fixesProvider(id)).value ?? <WalkFix>[]]
          ..sort((a, b) => a.stamp.compareTo(b.stamp));
    final route = fixes.isEmpty
        ? [for (final p in v['route'] ?? []) (p as List).cast<num>()]
        : portableRoute(fixes);
    Future<void> update(Map<String, dynamic> body) =>
        db.saveWellness('walk', id, w.day, body, expected: w.revision);
    return Scaffold(
      appBar: AppBar(title: const Text('Walk details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Panel([
            heading(
              DateFormat.yMMMd().add_jm().format(
                DateTime.parse(v['start']).toLocal(),
              ),
            ),
            const SizedBox(height: 12),
            if (route.isEmpty)
              const Text('No route stored on this device.')
            else
              WalkMap(route),
            const SizedBox(height: 14),
            Wrap(
              spacing: 23,
              runSpacing: 12,
              children: [
                stat('Distance', distance(v['meters'])),
                stat('Active time', elapsed(v['activeMs'])),
                stat(
                  'Total time',
                  elapsed(
                    DateTime.parse(v['end'])
                        .difference(DateTime.parse(v['start']))
                        .inMilliseconds,
                  ),
                ),
                stat(
                  'Average pace',
                  pace((v['meters'] as num).toDouble(), v['activeMs']),
                ),
                stat(
                  'Elevation gain',
                  v['ascent'] == null
                      ? '—'
                      : '${(v['ascent'] as num).round()} m',
                ),
                stat(
                  'Estimated active energy',
                  v['kcal'] == null
                      ? '—'
                      : '${(v['kcal'] as num).round()} kcal',
                ),
              ],
            ),
            if (v['kcal'] == null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'An energy estimate needs a manual weigh-in and recorded distance.',
                ),
              ),
          ]),
          Panel([
            heading('Privacy'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Back up this route'),
              subtitle: const Text(
                'Include this walk’s coordinates on your Tamble server.',
              ),
              value: v['route'] != null,
              onChanged: fixes.isEmpty && v['route'] == null
                  ? null
                  : (on) => perform(context, () async {
                      if (on &&
                          !await ask(
                            context,
                            'Back up route coordinates?',
                            'Save a private copy of this route on your server. Other devices signed in to your account can open it.',
                            'Back up',
                          )) {
                        return;
                      }
                      final body = {...v};
                      if (on) {
                        body['route'] = route;
                      } else {
                        body.remove('route');
                      }
                      await update(body);
                    }),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Share walk summary with assistants'),
              subtitle: const Text(
                'Share time, duration and distance. Coordinates stay private.',
              ),
              value: v['shareSummary'] == true,
              onChanged: (b) =>
                  perform(context, () => update({...v, 'shareSummary': b})),
            ),
            TextButton.icon(
              onPressed: () async {
                if (await ask(
                      context,
                      'Delete walk?',
                      'Remove the route and summary from this device and your synced account.',
                      'Delete',
                    ) &&
                    context.mounted) {
                  await perform(context, () async {
                    await db.saveWellness(
                      'walk',
                      id,
                      w.day,
                      null,
                      expected: w.revision,
                    );
                    if (context.mounted) Navigator.pop(context);
                  });
                }
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete walk'),
            ),
          ]),
        ],
      ),
    );
  }
}
