import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../database/app_database.dart';
import 'food.dart';

class DiaryEditor extends StatefulWidget {
  const DiaryEditor(this.entry, {super.key});
  final LocalFoodLog entry;
  @override
  State<DiaryEditor> createState() => _DiaryEditorState();
}

class _DiaryEditorState extends State<DiaryEditor> {
  final form = GlobalKey<FormState>();
  late final entry = widget.entry;
  late final Json food = entry.sourceJson == null
      ? {
          'name': entry.nameSnapshot,
          'portion': entry.portionSnapshot,
          'verifiedAt': entry.consumedAt.toUtc().toIso8601String(),
          'nutrients': {
            for (final e
                in (jsonDecode(entry.nutrientsSnapshotJson) as Json).entries)
              e.key: e.value == null ? null : e.value / entry.servings,
          },
        }
      : jsonDecode(entry.sourceJson!);
  late final Json nutrients = {for (final key in nutrientLabels.keys) key: food['nutrients'][key]};
  late String name = entry.nameSnapshot;
  late String portion = entry.portionSnapshot;
  late String note = entry.note ?? '';
  late double servings = entry.servings;
  late DateTime when = entry.consumedAt.toLocal();
  bool modified = false;

  Future<void> pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: when,
      firstDate: DateTime(1900),
      lastDate: DateUtils.dateOnly(
        when.isAfter(DateTime.now()) ? when : DateTime.now(),
      ),
    );
    if (date != null && mounted) {
      setState(
        () => when = DateTime(
          date.year,
          date.month,
          date.day,
          when.hour,
          when.minute,
        ),
      );
    }
  }

  Future<void> pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(when),
    );
    if (time != null && mounted) {
      setState(
        () => when = DateTime(
          when.year,
          when.month,
          when.day,
          time.hour,
          time.minute,
        ),
      );
    }
  }

  void save() {
    if (!form.currentState!.validate()) return;
    Navigator.pop(context, {
      'food': {
        ...food,
        'name': name.trim(),
        'portion': portion.trim(),
        'nutrients': nutrients,
        if (modified ||
            name.trim() != entry.nameSnapshot ||
            portion.trim() != entry.portionSnapshot)
          'modified': true,
      },
      'servings': servings,
      'consumedAt': when.toUtc().toIso8601String(),
      'note': note.trim().isEmpty ? null : note.trim(),
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit logged meal'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: name,
              decoration: const InputDecoration(labelText: 'Food or meal'),
              maxLength: 180,
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a name' : null,
              onChanged: (v) => name = v,
            ),
            TextFormField(
              initialValue: portion,
              decoration: const InputDecoration(
                labelText: 'Portion description',
              ),
              maxLength: 500,
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a portion' : null,
              onChanged: (v) => portion = v,
            ),
            TextFormField(
              initialValue: entry.servings.toString(),
              decoration: const InputDecoration(labelText: 'Servings eaten'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (v) {
                final n = double.tryParse(v ?? '');
                return n == null || !n.isFinite || n <= 0 || n > 1000000
                    ? 'Enter a positive serving count up to 1,000,000'
                    : null;
              },
              onChanged: (v) => servings = double.tryParse(v) ?? 0,
            ),
            Wrap(
              children: [
                TextButton.icon(
                  onPressed: pickDate,
                  icon: const Icon(Icons.calendar_today),
                  label: Text(DateFormat.yMMMd().format(when)),
                ),
                TextButton.icon(
                  onPressed: pickTime,
                  icon: const Icon(Icons.schedule),
                  label: Text(DateFormat.jm().format(when)),
                ),
              ],
            ),
            TextFormField(
              initialValue: note,
              maxLength: 1000,
              decoration: const InputDecoration(labelText: 'Note'),
              onChanged: (v) => note = v,
            ),
            ExpansionTile(
              title: const Text('Nutrition per serving'),
              maintainState: true,
              children: [
                for (final key in [
                  'caloriesKcal',
                  'proteinGrams',
                  'carbohydrateGrams',
                  'fatGrams',
                  'fiberGrams',
                ])
                  TextFormField(
                    initialValue: nutrients[key]?.toString() ?? '',
                    decoration: InputDecoration(
                      labelText: nutrientLabels[key],
                      hintText: 'Unknown',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      final n = double.tryParse(v);
                      return n != null &&
                              n.isFinite &&
                              n >= 0 &&
                              (n * servings).isFinite
                          ? null
                          : 'Enter a nonnegative number';
                    },
                    onChanged: (v) {
                      nutrients[key] = double.tryParse(v.trim());
                      modified = true;
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: save, child: const Text('Save changes')),
    ],
  );
}
