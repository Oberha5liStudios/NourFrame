part of 'screen.dart';

class _WeightChart extends StatelessWidget {
  const _WeightChart({
    required this.points,
    required this.today,
    required this.weeks,
    required this.unit,
    required this.factor,
    this.goal,
  });
  final List<Point> points;
  final DateTime today;
  final int weeks;
  final String unit;
  final double factor;
  final num? goal;
  @override
  Widget build(BuildContext context) {
    final start = shift(today, 1 - 7 * weeks), value = points.last.kg * factor;
    return Semantics(
      label:
          'Weight trend, ${points.length} points, latest ${number(value)} $unit',
      child: Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Column(
          children: [
            SizedBox(
              height: 124,
              width: double.infinity,
              child: CustomPaint(
                painter: _TrendPainter(
                  points,
                  start,
                  today,
                  factor,
                  unit,
                  goal,
                  Theme.of(context).colorScheme.surface,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 30, right: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (int i = 0; i < 4; i++)
                    Text(
                      DateFormat.MMMd().format(
                        shift(start, ((weeks * 7 - 1) * i / 3).round()),
                      ),
                      style: const TextStyle(color: muted, fontSize: 10),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(
    this.points,
    this.start,
    this.end,
    this.factor,
    this.unit,
    this.goal,
    this.surface,
  );
  final List<Point> points;
  final DateTime start, end;
  final double factor;
  final String unit;
  final num? goal;
  final Color surface;
  @override
  void paint(Canvas c, Size size) {
    final left = 33.0,
        right = size.width - 6,
        top = 15.0,
        bottom = size.height - 7;
    final values = points.map((p) => p.kg * factor).toList(),
        minVal = values.reduce(math.min),
        maxVal = values.reduce(math.max);
    final padding = math.max((maxVal - minVal) * .15, .7),
        low = minVal - padding,
        high = maxVal + padding;
    final span = math.max(1, end.difference(start).inDays);
    double y(num v) => bottom - (v - low) / (high - low) * (bottom - top);
    void label(String s, Offset at, Color color, {bool bold = false}) {
      final t = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: s,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      )..layout();
      t.paint(c, at);
    }

    for (int j = 0; j < 4; j++) {
      final val = low + (high - low) * j / 3, dy = y(val);
      c.drawLine(
        Offset(left, dy),
        Offset(right, dy),
        Paint()..color = muted.withValues(alpha: .15),
      );
      label(
        val.toStringAsFixed(high - low < 4 ? 1 : 0),
        Offset(0, dy - 6),
        muted,
      );
    }
    final dots = points
        .map(
          (p) => Offset(
            left +
                (calendar(p.day).difference(start).inDays / span).clamp(0, 1) *
                    (right - left),
            y(p.kg * factor),
          ),
        )
        .toList();
    final line = Path()..moveTo(dots.first.dx, dots.first.dy);
    for (final p in dots.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    final fill = Path.from(line)
      ..lineTo(dots.last.dx, bottom)
      ..lineTo(dots.first.dx, bottom)
      ..close();
    c.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [green.withValues(alpha: .22), green.withValues(alpha: .015)],
        ).createShader(Rect.fromLTRB(left, top, right, bottom)),
    );
    if (goal != null && goal! * factor >= low && goal! * factor <= high) {
      final h = y(goal! * factor);
      for (double x = left; x < right; x += 9) {
        c.drawLine(
          Offset(x, h),
          Offset(math.min(x + 4, right), h),
          Paint()..color = blue,
        );
      }
      label('Goal', Offset(left + 2, h - 12), blue);
    }
    c.drawPath(
      line,
      Paint()
        ..color = green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3
        ..strokeJoin = StrokeJoin.round,
    );
    for (final p in dots) {
      c.drawCircle(p, dots.length > 35 ? 1.6 : 2.5, Paint()..color = green);
    }
    final text = '${number(values.last)} $unit', w = text.length * 6.1 + 10;
    final x = (dots.last.dx - w / 2)
            .clamp(left, math.max(left, right - w))
            .toDouble(),
        dy = (dots.last.dy - 23).clamp(0.0, bottom - 16).toDouble();
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, dy, w, 17),
        const Radius.circular(5),
      ),
      Paint()..color = green,
    );
    label(text, Offset(x + 4, dy + 2), Colors.white, bold: true);
  }

  @override
  bool shouldRepaint(_TrendPainter old) => true;
}

class _Composition extends StatelessWidget {
  const _Composition({
    required this.data,
    required this.unit,
    required this.factor,
  });
  final ProgressData data;
  final String unit;
  final double factor;
  @override
  Widget build(BuildContext context) {
    final v = data
        .kind('composition')
        .map((r) => jsonDecode(r.document) as Json)
        .where(
          (v) => [
            'bodyFatPct',
            'fatMassKg',
            'fatFreeMassKg',
          ].any((k) => v[k] != null),
        )
        .firstOrNull;
    if (v == null) return const _Empty('Add a body composition measurement.');
    final wt = v['weightKg'] as num?,
        fat = v['fatMassKg'] as num?,
        free = v['fatFreeMassKg'] as num?;
    final pct =
        v['bodyFatPct'] as num? ??
        (wt != null && fat != null ? 100 * fat / wt : null);
    final fatMass = fat ?? (wt != null && pct != null ? wt * pct / 100 : null),
        leanMass =
            free ?? (wt != null && fatMass != null ? wt - fatMass : null),
        leanPct = free != null && wt != null
            ? 100 * free / wt
            : pct == null
            ? null
            : 100 - pct;
    Widget legend(String name, num? mass, num? percent, Color color) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          '${number(mass == null ? null : mass * factor)} $unit  ·  ${number(percent)}%',
          style: const TextStyle(fontSize: 11.5, color: muted),
        ),
        const SizedBox(height: 4),
        _Bar(value: (percent ?? 0) / 100, color: color),
      ],
    );
    return Row(
      children: [
        SizedBox.square(
          dimension: 92,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.square(
                dimension: 79,
                child: CircularProgressIndicator(
                  value: 1,
                  color: pct == null ? muted.withValues(alpha: .2) : blue,
                  strokeWidth: 10,
                ),
              ),
              if (pct != null)
                SizedBox.square(
                  dimension: 79,
                  child: CircularProgressIndicator(
                    value: (pct / 100).clamp(0, 1),
                    color: green,
                    strokeWidth: 10,
                  ),
                ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    number(wt == null ? null : wt * factor),
                    style: titleStyle,
                  ),
                  Text(
                    unit,
                    style: const TextStyle(fontSize: 11, color: muted),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            children: [
              legend('Fat Mass', fatMass, pct, green),
              const SizedBox(height: 11),
              legend('Fat-free Mass', leanMass, leanPct, blue),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.color});
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value.clamp(0, 1),
    minHeight: 5,
    borderRadius: BorderRadius.circular(6),
    color: color,
    backgroundColor: color.withValues(alpha: .13),
  );
}

class _Bars extends StatelessWidget {
  const _Bars({required this.values, required this.today});
  final List<double?> values;
  final DateTime today;
  @override
  Widget build(BuildContext context) {
    if (values.every((v) => v == null)) {
      return const _Empty(
        'Complete diary days with a calorie target to see adherence.',
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (int i = 0; i < values.length; i++)
          Expanded(
            child: Column(
              children: [
                Text(
                  values[i] == null ? '—' : '${values[i]!.round()}%',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  height: math.max(2.0, (values[i] ?? 0) * .55),
                  width: 20,
                  decoration: BoxDecoration(
                    color: values[i] == null
                        ? muted.withValues(alpha: .2)
                        : green,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  child: Text(
                    DateFormat('M/d').format(shift(today, -7 * (7 - i))),
                    style: const TextStyle(fontSize: 10, color: muted),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
