part of 'screen.dart';

class _Records extends ConsumerStatefulWidget {
  const _Records({required this.kind});
  final String kind;
  @override
  ConsumerState<_Records> createState() => _RecordsState();
}

class _RecordsState extends ConsumerState<_Records> {
  String? left, right;
  bool busy = false;
  AppDatabase get db => ref.read(databaseProvider);
  Future<void> edit(
    String type, {
    LocalWeighIn? weight,
    ProgressRecord? record,
    Json? seed,
  }) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => _Editor(type, weight: weight, record: record, seed: seed),
    ),
  );
  void message(String s) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
    }
  }

  Future<bool> confirm(String text, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(text),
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
  Future<void> remove(LocalWeighIn w) async {
    if (await confirm('Delete this weigh-in?', 'Delete')) {
      await db.progressWeight(
        w.measuredAt,
        w.kilograms,
        w.note ?? '',
        existing: w,
        remove: true,
      );
    }
  }

  Future<void> file(String kind) async {
    try {
      final now = DateTime.now(),
          d = await showDatePicker(
            context: context,
            initialDate: now,
            firstDate: DateTime(1900),
            lastDate: now,
          );
      if (d == null) return;
      final isPhoto = kind == 'photo',
          f = await openFile(
            acceptedTypeGroups: [
              XTypeGroup(
                label: isPhoto ? 'Photo' : 'PDF report',
                extensions: isPhoto ? ['png', 'jpg', 'jpeg'] : ['pdf'],
                mimeTypes: isPhoto
                    ? ['image/png', 'image/jpeg']
                    : ['application/pdf'],
                uniformTypeIdentifiers: isPhoto
                    ? ['public.png', 'public.jpeg']
                    : ['com.adobe.pdf'],
              ),
            ],
          );
      if (f == null) return;
      if (await f.length() > 12 * 1024 * 1024) {
        throw StateError('Choose a file up to 12 MB.');
      }
      final b = await f.readAsBytes(),
          png =
              b.length >= 8 &&
              b.take(8).join(',') == '137,80,78,71,13,10,26,10',
          jpg = b.length >= 3 && b.take(3).join(',') == '255,216,255',
          pdf = b.length >= 5 && String.fromCharCodes(b.take(5)) == '%PDF-';
      if (isPhoto ? !png && !jpg : !pdf) {
        throw StateError('Choose a valid JPEG, PNG or PDF.');
      }
      await db.attachProgress(
        dayKey(d),
        kind,
        png
            ? 'image/png'
            : jpg
            ? 'image/jpeg'
            : 'application/pdf',
        b,
      );
      message('Saved privately on this device');
    } catch (e) {
      message(
        e is StateError ? e.message.toString() : 'Could not import this file.',
      );
    }
  }

  Future<void> openReport(ProgressRecord r) async {
    try {
      final bytes = await ref.read(apiProvider).progressFile(db, r.id),
          dir = await getTemporaryDirectory(),
          folder = await Directory('${dir.path}/nourframe-${db.filename}').create(recursive:true),
          f = File('${folder.path}/${r.id}.pdf');
      await f.writeAsBytes(bytes, flush: true);
      final result = await OpenFilex.open(f.path, type: 'application/pdf');
      if (result.type != ResultType.done) {
        message('A PDF viewer is needed to open this report.');
      }
    } catch (_) {
      message('Connect to load the original report.');
    }
  }

  Future<void> decide(ProgressRecord r, bool approve) async {
    final value = jsonDecode(r.document) as Json;
    final changes = {
      for (final key in _proposalKeys)
        if (value[key] is num) key: value[key],
    };
    final amounts = changes.entries.map((e) => '${nutrientLabels[e.key]} · ${e.value}').join('\n');
    if (!await confirm(
          approve
              ? 'Apply these daily targets?\n\n$amounts'
              : 'Decline this suggestion?',
          approve ? 'Apply target' : 'Decline',
        ) ||
        !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      await ref.read(nutritionSyncProvider)(DateTime.now());
      await ref.read(apiProvider).progress('decide_nutrition_proposal', {
        'id': r.id,
        'revision': r.revision,
        'date': dayKey(DateTime.now()),
        'approve': approve,
        'mutationId': plannerId(),
      });
      await ref.read(nutritionSyncProvider)(DateTime.now());
      message(approve ? 'Daily target updated' : 'Suggestion declined');
    } catch (_) {
      message(
        'Could not confirm this change. Refresh and check the current target.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget button(String s, VoidCallback f, [IconData i = Icons.add]) =>
      OutlinedButton.icon(
        onPressed: f,
        icon: Icon(i, size: 17),
        label: Text(s),
      );
  Widget note(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(text, style: const TextStyle(color: muted, fontSize: 13)),
  );
  String readable(String k) =>
      _labels[k] ??
      nutrientLabels[k] ??
      {
        'summary': 'Week ending summary',
        'completeDays': 'Complete diary days',
        'assessedDays': 'Days with targets',
        'metDays': 'Days within target',
        'percent': 'Calorie adherence (%)',
        'proteinPercent': 'Protein adherence (%)',
        'streak': 'Adherence streak (days)',
        'averages': 'Daily nutrient averages',
        'plannedMeals': 'Planned meals',
        'loggedMeals': 'Diary entries',
        'restaurantEntries': 'Restaurant entries',
        'homePreparedEntries': 'Home-prepared entries',
        'unspecifiedEntries': 'Entries with unknown meal source',
        'performance': 'Workout performance',
        'averageKg': 'Average weight (kg)',
        'weeklyChangeKg': 'Weekly change (kg)',
        'decidedAt': 'Decision time',
      }[k] ??
      k;
  List<Widget> details(Json value) => [
    for (final e in value.entries)
      if (e.value != null &&
          ![
            'id',
            'reportId',
            'mime',
            'sha256',
            'bytes',
            'local',
            'targetRevision',
            '_recordedAt',
          ].contains(e.key))
        if (e.value is Map) ...[
          Text(
            readable(e.key),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          ...details(Map<String, dynamic>.from(e.value)),
        ] else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              '${readable(e.key)} · ${e.value is double ? number(e.value) : e.value}',
            ),
          ),
  ];
  Widget record(ProgressRecord r, String label, {String? editAs}) {
    final v = jsonDecode(r.document) as Json;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ExpansionTile(
        title: Text(label),
        subtitle: Text(r.day),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...details(v),
          if (v['reportId'] != null)
            button('Open original report', () {
              final report = ref
                  .read(progressRecordsProvider)
                  .value
                  ?.where((r) => r.id == v['reportId'])
                  .firstOrNull;
              if (report != null) openReport(report);
            }, Icons.picture_as_pdf),
          if (editAs != null)
            button('Edit', () => edit(editAs, record: r), Icons.edit_outlined),
          if (r.kind == 'proposal' && v['status'] == 'pending')
            Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: busy ? null : () => decide(r, true),
                  child: const Text('Approve target'),
                ),
                TextButton(
                  onPressed: busy ? null : () => decide(r, false),
                  child: const Text('Decline'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ProgressData(
      [...ref.watch(progressWeightsProvider).value ?? []]
        ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt)),
      ref.watch(progressRecordsProvider).value ?? [],
      calendar(DateTime.now()),
      foods: ref.watch(progressFoodsProvider).value ?? [],
      queue: ref.watch(progressQueueProvider).value ?? [],
    );
    final content = <Widget>[], section = widget.kind;
    final unit = data.latest('preference')?['unit'] == 'kg' ? 'kg' : 'lb',
        factor = unit == 'kg' ? 1.0 : 2.20462262;
    switch (section) {
      case 'Weight history':
        final avg7 = data.weightMean(7),
            avg14 = data.weightMean(14),
            points = data.points
                .where((p) => !p.day.isBefore(shift(data.today, -29)))
                .toList(),
            xs = points
                .map((p) => p.day.difference(shift(data.today, -29)).inDays)
                .toList(),
            x = average(xs),
            y = average(points.map((p) => p.kg));
        double cov = 0, variance = 0;
        for (int i = 0; i < points.length; i++) {
          cov += (xs[i] - x!) * (points[i].kg - y!);
          variance += math.pow(xs[i] - x, 2);
        }
        final goal = data.latest('goal')?['targetKg'] as num?;
        final startWeight = data.weights.firstOrNull?.kilograms,
            currentWeight = data.weights.lastOrNull?.kilograms;
        final fraction =
            goal != null &&
                startWeight != null &&
                currentWeight != null &&
                goal != startWeight
            ? ((currentWeight - startWeight) / (goal - startWeight))
                  .clamp(0.0, 1.0)
                  .toDouble()
            : null;
        content.addAll([
          Wrap(
            spacing: 8,
            children: [
              button('Log weight', () => edit('Weight')),
              button(
                'Show ${unit == 'kg' ? 'lb' : 'kg'}',
                () => db.putProgress(
                  'weight-unit',
                  'preference',
                  dayKey(DateTime.now()),
                  1,
                  {'unit': unit == 'kg' ? 'lb' : 'kg'},
                ),
                Icons.swap_horiz,
              ),
            ],
          ),
          note(
            '7-day average  ${number(avg7 == null ? null : avg7 * factor)} $unit\n14-day average  ${number(avg14 == null ? null : avg14 * factor)} $unit\n30-day trend  ${signed(variance > 0 ? cov / variance * 7 * factor : null)} $unit/week${goal != null ? '\nMilestone  ${number(goal * factor)} $unit' : ''}',
          ),
          if (fraction != null) ...[
            _Bar(value: fraction, color: green),
            note(
              '${(fraction * 100).round()}% of the change to your weight milestone',
            ),
          ],
          for (final w in data.weights.reversed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${number(w.kilograms * factor)} $unit'),
              subtitle: Text(
                '${DateFormat.yMMMd().add_jm().format(w.measuredAt.toLocal())}${(w.note ?? '').isEmpty ? '' : '\n${w.note}'}',
              ),
              onTap: () => edit('Weight', weight: w),
              trailing: IconButton(
                onPressed: () => remove(w),
                tooltip: 'Delete weigh-in',
                icon: const Icon(Icons.delete_outline),
              ),
            ),
        ]);
      case 'Measurements':
        content.addAll([
          Wrap(
            spacing: 8,
            children: [
              button('Body composition', () => edit('Composition')),
              button('Circumference', () => edit('Circumference')),
            ],
          ),
          for (final r in data.kind('composition'))
            record(r, jsonDecode(r.document)['method'], editAs: 'Composition'),
          for (final r in data.kind('measurement'))
            record(r, jsonDecode(r.document)['name'], editAs: 'Circumference'),
        ]);
      case 'Photos & reports':
        final photos = data.kind('photo').reversed.toList(),
            reports = data.kind('report');
        Widget photo(String id, ValueChanged<String> f) {
          final labels = {
            for (int i = 0; i < photos.length; i++)
              photos[i].id: '${photos[i].day} · ${i + 1}',
          };
          return Expanded(
            child: Column(
              children: [
                _Menu<String>(value: id, options: labels, onChange: f),
                _Photo(key: ValueKey(id), id: id),
              ],
            ),
          );
        }
        content.addAll([
          Wrap(
            spacing: 8,
            children: [
              button('Add photo', () => file('photo')),
              button('Add PDF report', () => file('report')),
            ],
          ),
          if (photos.isNotEmpty) ...[
            note('Compare photos by date'),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                photo(left ?? photos.first.id, (v) => setState(() => left = v)),
                if (photos.length > 1) ...[
                  const SizedBox(width: 8),
                  photo(
                    right ?? photos.last.id,
                    (v) => setState(() => right = v),
                  ),
                ],
              ],
            ),
          ],
          for (final r in reports)
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Original report'),
              subtitle: Text(r.day),
              onTap: () => openReport(r),
            ),
          if (photos.isEmpty && reports.isEmpty)
            note('Your photos and original reports appear here in date order.'),
        ]);
      case 'Diary completeness':
        content.addAll([
          button('Record diary day', () => edit('Diary day')),
          note(
            'A complete day counts toward calorie adherence when recorded intake is within 10% of that day’s target. Days with missing calories or targets are excluded.',
          ),
          if (data.cache['month'] != null)
            ExpansionTile(
              title: const Text('Last 30 days'),
              children: details(data.cache['month']),
            ),
          for (final r in data.kind('day'))
            record(
              r,
              jsonDecode(r.document)['complete'] == true
                  ? 'Complete diary'
                  : 'Partial diary',
              editAs: 'Diary day',
            ),
        ]);
      case 'Weekly check-ins':
        content.addAll([
          button('Weekly check-in', () => edit('Weekly check-in')),
          note(
            'Choose the week ending date. Recorded nutrition and weight averages are added when the check-in syncs.',
          ),
          for (final r in data.kind('checkin'))
            record(r, 'Week ending ${r.day}', editAs: 'Weekly check-in'),
        ]);
      case 'Goals & coaching':
        final energy = data.energy,
            kcal = energy['kcal'],
            suggestion = energy['suggestion'];
        content.addAll([
          _Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Estimated expenditure', style: titleStyle),
                Text(
                  kcal == null ? 'More information needed' : '$kcal kcal/day',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                note(
                  energy['basis'] ?? 'Add a measured RMR or predicted BMR and an activity multiplier for an initial estimate.',
                ),
                if (energy.isNotEmpty)
                  Text(
                    '${energy['completeDays']}/28 complete intake days · ${energy['confidence']} confidence',
                    style: const TextStyle(fontSize: 12),
                  ),
                note(
                  'The adaptive estimate uses 28 days of intake and averaged weights from the first and last weeks. Weight shifts can include water.',
                ),
                if (suggestion != null)
                  button(
                    'Review $suggestion kcal/day',
                    () => edit(
                      'Target proposal',
                      seed: {
                        'caloriesKcal': suggestion,
                        'reason': '28-day estimate and selected goal rate.',
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              button('Set goal', () => edit('Goal')),
              button('Add review', () => edit('Coaching review')),
              button('Suggest target', () => edit('Target proposal')),
            ],
          ),
          for (final r
              in data.records
                  .where((r) => ['goal', 'review', 'proposal'].contains(r.kind))
                  .toList()
                ..sort(compareProgressRecords))
            record(
              r,
              r.kind == 'goal'
                  ? 'Personal goal'
                  : r.kind == 'review'
                  ? 'Coaching review'
                  : 'Target suggestion · ${jsonDecode(r.document)['status']}',
            ),
          if ((data.cache['history'] as List? ?? []).isNotEmpty)
            ExpansionTile(
              title: const Text('Daily target history'),
              children: [
                for (final h in data.cache['history'])
                  ListTile(
                    title: Text(
                      '${h['targets']['caloriesKcal'] ?? '—'} kcal/day',
                    ),
                    subtitle: Text(h['date']),
                  ),
              ],
            ),
        ]);
    }
    final conflicts = data.kind('conflict');
    return Scaffold(
      appBar: AppBar(title: Text(section)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ...content,
            if (conflicts.isNotEmpty)
              ExpansionTile(
                title: const Text('Sync conflicts'),
                children: [
                  for (final r in conflicts)
                    ListTile(
                      title: Text(jsonDecode(r.document)['message']),
                      subtitle: Text(
                        '${jsonDecode(r.document)['request']['action'] ?? 'File'} · ${r.day}',
                      ),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text('Unsynced change'),
                          content: SingleChildScrollView(
                            child: Text(
                              const JsonEncoder.withIndent('  ')
                                  .convert(jsonDecode(r.document)['request']),
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(c),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Photo extends ConsumerStatefulWidget {
  const _Photo({super.key, required this.id});
  final String id;
  @override
  ConsumerState<_Photo> createState() => _PhotoState();
}

class _PhotoState extends ConsumerState<_Photo> {
  late final Future<Uint8List> bytes;
  @override
  void initState() {
    super.initState();
    bytes = ref
        .read(apiProvider)
        .progressFile(ref.read(databaseProvider), widget.id);
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 3 / 4,
    child: FutureBuilder(
      future: bytes,
      builder: (context, s) => s.hasData
          ? Image.memory(s.data!, fit: BoxFit.contain, cacheWidth: 850)
          : Center(
              child: s.hasError
                  ? const Text('Unavailable offline')
                  : const CircularProgressIndicator(),
            ),
    ),
  );
}
