part of 'screen.dart';

const _labels = <String, String>{
  'weight': 'Weight',
  'note': 'Notes',
  'method': 'Measurement method',
  'source': 'Source or device',
  'weightKg': 'Weight at measurement (kg)',
  'bodyFatPct': 'Body fat (%)',
  'fatMassKg': 'Fat mass (kg)',
  'fatFreeMassKg': 'Fat-free mass (kg)',
  'leanSoftTissueKg': 'Lean soft tissue (kg)',
  'boneMineralKg': 'Bone mineral content (kg)',
  'muscleKg': 'Skeletal muscle (kg)',
  'measuredRmr': 'Measured RMR (kcal/day)',
  'name': 'Measurement site',
  'centimeters': 'Circumference (cm)',
  'steps': 'Average daily steps',
  'workoutsPlanned': 'Workouts planned',
  'workoutsCompleted': 'Workouts completed',
  'strength': 'Strength progression',
  'hunger': 'Hunger (1–5)',
  'energy': 'Energy (1–5)',
  'sleep': 'Sleep (1–5)',
  'recovery': 'Recovery (1–5)',
  'notes': 'Notes',
  'targetKg': 'Weight milestone (kg)',
  'targetBodyFatPct': 'Body fat milestone (%)',
  'rateKgWeek': 'Target change (kg/week)',
  'activityFactor': 'Activity multiplier (1.2–2.5)',
  'predictedBmr': 'Predicted BMR (kcal/day)',
  'trainingCalories': 'Training-day target (kcal)',
  'restCalories': 'Rest-day target (kcal)',
  'observations': 'Observations',
  'nutrition': 'Nutrition suggestions',
  'activity': 'Activity suggestions',
  'mealPlan': 'Proposed meal plan',
  'milestones': 'Upcoming milestones',
  'questions': 'Follow-up questions',
  'caloriesKcal': 'Suggested daily target (kcal)',
  'proteinGrams': 'Protein (g/day)',
  'carbohydrateGrams': 'Carbohydrates (g/day)',
  'fatGrams': 'Fat (g/day)',
  'fiberGrams': 'Fiber (g/day)',
  'reason': 'Reason',
  'mode': 'Goal',
  'dayType': 'Day type',
  'sourceLabel': 'Source',
  'status': 'Status',
  'complete': 'Diary marked complete',
  'eligible': 'Eligible for calorie suggestions',
};
const _proposalKeys = ['caloriesKcal', 'proteinGrams', 'carbohydrateGrams', 'fatGrams', 'fiberGrams'];
const _fields = {
  'Weight': ['weight', 'note'],
  'Composition': [
    'method',
    'source',
    'weightKg',
    'bodyFatPct',
    'fatMassKg',
    'fatFreeMassKg',
    'leanSoftTissueKg',
    'boneMineralKg',
    'muscleKg',
    'measuredRmr',
    'note',
  ],
  'Circumference': ['name', 'centimeters', 'note'],
  'Weekly check-in': [
    'workoutsPlanned',
    'workoutsCompleted',
    'steps',
    'strength',
    'hunger',
    'energy',
    'sleep',
    'recovery',
    'notes',
  ],
  'Goal': [
    'targetKg',
    'targetBodyFatPct',
    'rateKgWeek',
    'predictedBmr',
    'activityFactor',
    'trainingCalories',
    'restCalories',
  ],
  'Coaching review': [
    'observations',
    'nutrition',
    'activity',
    'mealPlan',
    'milestones',
    'questions',
  ],
  'Target proposal': [..._proposalKeys, 'reason'],
  'Diary day': <String>[],
};
const _numbers = <String, (double, double)>{
  'weightKg': (.1, 700),
  'bodyFatPct': (.1, 99.9),
  'fatMassKg': (.01, 700),
  'fatFreeMassKg': (.01, 700),
  'leanSoftTissueKg': (.01, 700),
  'boneMineralKg': (.01, 30),
  'muscleKg': (.01, 400),
  'measuredRmr': (1, 8000),
  'centimeters': (.1, 500),
  'steps': (0, 200000),
  'workoutsPlanned': (0, 100),
  'workoutsCompleted': (0, 100),
  'hunger': (1, 5),
  'energy': (1, 5),
  'sleep': (1, 5),
  'recovery': (1, 5),
  'targetKg': (20, 700),
  'targetBodyFatPct': (.1, 99.9),
  'rateKgWeek': (-.45, .45),
  'activityFactor': (1.2, 2.5),
  'predictedBmr': (500, 6000),
  'trainingCalories': (1500, 6500),
  'restCalories': (1500, 6500),
  'caloriesKcal': (1500, 6500),
  'proteinGrams': (0, double.infinity),
  'carbohydrateGrams': (0, double.infinity),
  'fatGrams': (0, double.infinity),
  'fiberGrams': (0, double.infinity),

};
const _integers = {
  'steps',
  'workoutsPlanned',
  'workoutsCompleted',
  'hunger',
  'energy',
  'sleep',
  'recovery',
  'trainingCalories',
  'restCalories',
  'caloriesKcal',
};
const _actions = {
  'Composition': 'log_body_composition',
  'Circumference': 'log_body_measurement',
  'Weekly check-in': 'create_weekly_check_in',
  'Goal': 'save_progress_goal',
  'Diary day': 'set_diary_completeness',
  'Coaching review': 'save_coaching_review',
  'Target proposal': 'propose_nutrition_target_update',
};

class _Editor extends ConsumerStatefulWidget {
  const _Editor(this.type, {this.weight, this.record, this.seed});
  final String type;
  final LocalWeighIn? weight;
  final ProgressRecord? record;
  final Json? seed;
  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late DateTime date;
  String unit = 'lb', mode = 'maintain', dayType = 'regular', performance = '';
  String? reportId, error;
  bool busy = false, eligible = false, complete = true;
  final fields = <String, TextEditingController>{};
  @override
  void initState() {
    super.initState();
    final existing = widget.record,
        v =
            widget.seed ??
            (existing == null
                ? <String, dynamic>{}
                : jsonDecode(existing.document) as Json);
    date =
        widget.weight?.measuredAt.toLocal() ??
        (existing != null ? DateTime.parse(existing.day) : DateTime.now());
    mode = v['mode'] ?? mode;
    performance = v['performance'] ?? '';
    dayType = v['dayType'] ?? dayType;
    eligible = v['eligible'] ?? false;
    complete = v['complete'] ?? true;
    reportId = v['reportId'];
    for (final key in _fields[widget.type]!) {
      fields[key] = TextEditingController(
        text:
            (v[key] ??
                    (key == 'rateKgWeek'
                        ? 0
                        : key == 'method'
                        ? 'DEXA'
                        : ''))
                .toString(),
      );
    }
    if (widget.type == 'Weight') {
      fields['note']!.text = widget.weight?.note ?? '';
      final pref = ref
          .read(progressRecordsProvider)
          .value
          ?.where((r) => r.id == 'weight-unit')
          .firstOrNull;
      unit = pref == null ? 'lb' : jsonDecode(pref.document)['unit'];
      if (widget.weight != null) {
        fields['weight']!.text = number(
          widget.weight!.kilograms * (unit == 'kg' ? 1 : 2.20462262),
          digits: 2,
        );
      }
    }
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> chooseDay() async {
    final d = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (d != null) {
      setState(
        () => date = DateTime(d.year, d.month, d.day, date.hour, date.minute),
      );
    }
  }

  Future<void> chooseTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(date),
    );
    if (t != null) {
      setState(
        () =>
            date = DateTime(date.year, date.month, date.day, t.hour, t.minute),
      );
    }
  }

  void require(bool ok, String message) {
    if (!ok) throw StateError(message);
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final type = widget.type,
          db = ref.read(databaseProvider),
          day = dayKey(date),
          v = <String, dynamic>{};
      for (final e in fields.entries) {
        final s = e.value.text.trim();
        if (s.isEmpty) continue;
        final bounds = _numbers[e.key];
        if (bounds == null && e.key != 'weight') {
          require(
            s.length <= (['name', 'method'].contains(e.key) ? 80 : 1500),
            'Shorten ${_labels[e.key]}.',
          );
          v[e.key] = s;
          continue;
        }
        final n = _integers.contains(e.key)
            ? int.tryParse(s)
            : double.tryParse(s);
        require(
          n != null &&
              n.isFinite &&
              (bounds == null || n >= bounds.$1 && n <= bounds.$2),
          'Check ${_labels[e.key]}${bounds == null ? '' : ' (${bounds.$1} to ${bounds.$2})'}.',
        );
        v[e.key] = n;
      }
      if (type == 'Weight') {
        final kg =
            ((v['weight'] as num?) ?? 0) / (unit == 'kg' ? 1 : 2.20462262);
        require(
          kg >= 20 && kg <= 700,
          'Enter a weight between 20 and 700 kg (44.1–1543.2 lb).',
        );
        require(!date.isAfter(DateTime.now()), 'Choose a time in the past.');
        await db.progressWeight(
          date,
          kg,
          v['note'] ?? '',
          existing: widget.weight,
        );
        await db.putProgress('weight-unit', 'preference', day, 1, {
          'unit': unit,
        });
      } else {
        if (type == 'Composition') {
          require(
            v['method'] != null && v.keys.any((k) => _numbers.containsKey(k)),
            'Enter a method and at least one measurement.',
          );
          if (v['weightKg'] != null) {
            require(
              [
                'fatMassKg',
                'fatFreeMassKg',
                'leanSoftTissueKg',
                'muscleKg',
              ].every((k) => v[k] == null || v[k] <= v['weightKg']),
              'Component mass exceeds weight.',
            );
          }
          if (reportId != null) v['reportId'] = reportId;
        }
        if (type == 'Circumference') {
          require(
            v['name'] != null && v['centimeters'] != null,
            'Enter the measurement site and circumference.',
          );
        }
        if (type == 'Weekly check-in') {
          if (performance.isNotEmpty) v['performance'] = performance;
          require(v.isNotEmpty, 'Record at least one observation.');
          require(
            v['workoutsCompleted'] == null && v['workoutsPlanned'] == null ||
                v['workoutsCompleted'] != null && v['workoutsPlanned'] != null,
            'Enter both planned and completed workout counts.',
          );
        }
        if (type == 'Diary day') {
          v.addAll({'complete': complete, 'dayType': dayType});
        }
        if (type == 'Goal') {
          v.addAll({'mode': mode, 'eligible': eligible});
          v['rateKgWeek'] ??= 0;
          require(
            mode == 'lose'
                ? v['rateKgWeek'] <= 0
                : mode == 'gain'
                ? v['rateKgWeek'] >= 0
                : v['rateKgWeek'] == 0,
            'Set the weekly change to match your goal.',
          );
        }
        if (type == 'Coaching review') {
          require(v['observations'] != null, 'Enter an observation.');
        }
        if (type == 'Target proposal') {
          final target = await db.select(db.dailyTargets).getSingleOrNull();
          require(
            v['reason'] != null && _proposalKeys.any(v.containsKey),
            'Enter a proposed target and a reason.',
          );
          v['targetRevision'] = target?.revision ?? 0;
          final base = target == null ? null : jsonDecode(target.document)['caloriesKcal'];
          require(
            base == null || v['caloriesKcal'] == null || (base - v['caloriesKcal']).abs() <= 100,
            'Choose a change of up to 100 kcal/day.',
          );
        }
        final kind = progressKinds[_actions[type]!]!;
        final existing =
            widget.record ??
            (['day', 'checkin'].contains(kind)
                ? await (db.select(db.progressRecords)
                        ..where((r) => r.kind.equals(kind) & r.day.equals(day)))
                      .getSingleOrNull()
                : null);
        if (kind == 'checkin' && widget.record == null && existing != null) {
          throw StateError(
            'A check-in already exists for this date. Open it in the list to edit.',
          );
        }
        await db.saveProgress(
          _actions[type]!,
          day,
          v,
          recordId: existing?.id,
          revision: existing?.revision ?? 0,
          zone: NotificationService.instance.localTimeZone,
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is StateError
              ? e.message.toString()
              : 'Could not save the record.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.type,
        rs = ref.watch(progressRecordsProvider).value ?? [],
        reports = rs.where((r) => r.kind == 'report');
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t == 'Weight'
              ? (widget.weight == null ? 'Log weight' : 'Edit weight')
              : t,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_month_outlined),
              title: Text(t == 'Weekly check-in' ? 'Week ending' : 'Date'),
              subtitle: Text(DateFormat.yMMMd().format(date)),
              onTap: widget.record == null ? chooseDay : null,
            ),
            if (t == 'Weight')
              Row(
                children: [
                  TextButton.icon(
                    onPressed: chooseTime,
                    icon: const Icon(Icons.schedule),
                    label: Text(TimeOfDay.fromDateTime(date).format(context)),
                  ),
                  const Spacer(),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'lb', label: Text('lb')),
                      ButtonSegment(value: 'kg', label: Text('kg')),
                    ],
                    selected: {unit},
                    onSelectionChanged: (s) => setState(() {
                      final n = double.tryParse(fields['weight']!.text);
                      unit = s.first;
                      if (n != null) {
                        fields['weight']!.text = number(
                          n * (unit == 'kg' ? 1 / 2.20462262 : 2.20462262),
                          digits: 2,
                        );
                      }
                    }),
                  ),
                ],
              ),
            if (t == 'Weekly check-in')
              _Choice('Workout performance', performance, const {
                '': 'Unreported',
                'improving': 'Improving',
                'steady': 'Steady',
                'declining': 'Declining',
              }, (p) => setState(() => performance = p)),
            if (t == 'Diary day') ...[
              _Choice('Day type', dayType, const {
                'regular': 'Regular',
                'training': 'Training',
                'rest': 'Rest',
              }, (v) => setState(() => dayType = v)),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: complete,
                onChanged: (v) => setState(() => complete = v),
                title: const Text('Diary complete'),
                subtitle: const Text(
                  'Include this day in adherence and expenditure. An empty, complete diary records zero intake.',
                ),
              ),
            ],
            if (t == 'Goal') ...[
              _Choice('Goal', mode, const {
                'maintain': 'Maintain weight',
                'lose': 'Lose weight',
                'gain': 'Gain weight',
                'composition': 'Body composition',
              }, (v) => setState(() => mode = v)),
              CheckboxListTile(
                value: eligible,
                onChanged: (v) => setState(() => eligible = v ?? false),
                title: const Text('Enable calorie suggestions'),
                subtitle: const Text(
                  'For adults 18+ who are not pregnant or breastfeeding. Leave off if a clinician manages your nutrition.',
                ),
              ),
            ],
            for (final k in _fields[t]!)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: TextField(
                  controller: fields[k],
                  keyboardType: _numbers.containsKey(k) || k == 'weight'
                      ? const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        )
                      : TextInputType.text,
                  decoration: InputDecoration(
                    labelText: k == 'weight' ? 'Weight ($unit)' : _labels[k],
                  ),
                ),
              ),
            if (t == 'Composition' && reports.isNotEmpty)
              _Choice('Original report', reportId ?? '', {
                '': 'None',
                for (final r in reports)
                  r.id: 'PDF · ${r.day} · ${r.id.substring(0, 4)}',
              }, (v) => setState(() => reportId = v == '' ? null : v)),
            if (t == 'Composition' && reports.isEmpty)
              const Text(
                'To attach an original PDF, add it in Photos & reports first.',
                style: TextStyle(color: muted),
              ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: busy ? null : save,
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice(this.label, this.value, this.options, this.change);
  final String label, value;
  final Map<String, String> options;
  final ValueChanged<String> change;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    trailing: _Menu<String>(value: value, options: options, onChange: change),
  );
}
