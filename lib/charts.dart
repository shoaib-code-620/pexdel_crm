import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'crm_store.dart';
import 'theme.dart';

/// What a chart can plot, month by month.
const chartMetrics = <String, String>{
  'revenue': 'Revenue',
  'deals': 'Deals closed',
  'avg': 'Average deal',
  'leads': 'New leads',
  'signups': 'Viewrec signups',
};

const chartKinds = <String, IconData>{
  'area': Icons.area_chart_rounded,
  'line': Icons.show_chart_rounded,
  'bar': Icons.bar_chart_rounded,
};

bool _isMoneyMetric(String m) => m == 'revenue' || m == 'avg';

int _countIn(CrmStore crm, String module, DateTime m) => crm.list(module).where((r) {
      final d = DateTime.tryParse('${r['createdAt']}');
      return d != null && d.year == m.year && d.month == m.month;
    }).length;

double metricValue(CrmStore crm, String metric, DateTime m) => switch (metric) {
      'deals' => crm.dealsInMonth(m).toDouble(),
      'avg' => crm.dealsInMonth(m) == 0 ? 0 : crm.revenueInMonth(m) / crm.dealsInMonth(m),
      'leads' => _countIn(crm, 'leads', m).toDouble(),
      'signups' => _countIn(crm, 'viewrec', m).toDouble(),
      _ => crm.revenueInMonth(m),
    };

String _compact(double v, bool money) {
  final a = v.abs();
  String n;
  if (a >= 1e6) {
    n = '${(v / 1e6).toStringAsFixed(a >= 1e7 ? 0 : 1)}M';
  } else if (a >= 1e3) {
    n = '${(v / 1e3).toStringAsFixed(a >= 1e4 ? 0 : 1)}k';
  } else {
    n = v.toStringAsFixed(0);
  }
  n = n.replaceAll('.0', '');
  return money ? '\$$n' : n;
}

/// A rounded-up maximum so the four grid steps are whole, tidy numbers.
double _niceMax(double v, bool money) {
  if (v <= 4) return 4;
  if (!money && v <= 40) return (v / 4).ceil() * 4.0;
  final e = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
  final f = v / e;
  final nf = f <= 1 ? 1 : f <= 2 ? 2 : f <= 4 ? 4 : f <= 8 ? 8 : 10;
  return nf * e;
}

/// A dashboard chart whose metric, type and range the user can change.
class TrendChart extends StatefulWidget {
  final CrmStore crm;
  final String id;
  const TrendChart(this.crm, this.id, {super.key});
  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? sel;

  Map<String, dynamic> get cfg => widget.crm.charts[widget.id] ?? const {};
  String get metric => '${cfg['metric'] ?? 'revenue'}';
  String get kind => '${cfg['kind'] ?? 'area'}';
  int get months => (cfg['months'] as int?) ?? 6;

  void _options() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: widget.crm,
        builder: (_, __) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Chart options', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            const Text('SHOW', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: Colors.black45)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final e in chartMetrics.entries)
                ChoiceChip(label: Text(e.value), selected: metric == e.key, onSelected: (_) { HapticFeedback.selectionClick(); widget.crm.setChart(widget.id, metric: e.key); setState(() => sel = null); }),
            ]),
            const SizedBox(height: 16),
            const Text('CHART TYPE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: Colors.black45)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [for (final e in chartKinds.entries) ButtonSegment(value: e.key, icon: Icon(e.value, size: 20), label: Text(e.key[0].toUpperCase() + e.key.substring(1)))],
              selected: {kind},
              onSelectionChanged: (v) => widget.crm.setChart(widget.id, kind: v.first),
            ),
            const SizedBox(height: 16),
            const Text('RANGE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: Colors.black45)),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [ButtonSegment(value: 3, label: Text('3 months')), ButtonSegment(value: 6, label: Text('6 months')), ButtonSegment(value: 12, label: Text('12 months'))],
              selected: {months},
              onSelectionChanged: (v) { widget.crm.setChart(widget.id, months: v.first); setState(() => sel = null); },
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final ms = [for (var i = months - 1; i >= 0; i--) DateTime(now.year, now.month - i, 1)];
    final values = [for (final m in ms) metricValue(widget.crm, metric, m)];
    final isMoney = _isMoneyMetric(metric);
    final last = values.last, prev = values.length > 1 ? values[values.length - 2] : 0.0;
    final delta = prev == 0 ? (last == 0 ? 0.0 : 100.0) : (last - prev) / prev * 100;
    final shown = sel ?? values.length - 1;
    final fmt = months > 6 ? 'MMM' : 'MMM';

    String full(double v) => isMoney ? money(v) : v.toStringAsFixed(0);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(24), border: Border.all(color: hair)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((chartMetrics[metric] ?? '').toUpperCase(), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: Colors.black54)),
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(full(values[shown]), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -1)))),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(DateFormat('MMMM').format(ms[shown]), style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600, fontSize: 12.5)),
              ),
            ]),
            if (sel == null || sel == values.length - 1)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(delta >= 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 14, color: delta >= 0 ? const Color(0xFF2F7D4F) : const Color(0xFFB83A2E)),
                  const SizedBox(width: 2),
                  Text('${delta.abs().toStringAsFixed(0)}% vs last month', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: delta >= 0 ? const Color(0xFF2F7D4F) : const Color(0xFFB83A2E))),
                ]),
              ),
          ])),
          for (final e in chartKinds.entries)
            InkResponse(
              onTap: () { HapticFeedback.selectionClick(); widget.crm.setChart(widget.id, kind: e.key); },
              radius: 20,
              child: Container(
                width: 34, height: 34, margin: const EdgeInsets.only(left: 4),
                decoration: BoxDecoration(color: kind == e.key ? ink : Colors.transparent, borderRadius: BorderRadius.circular(11), border: Border.all(color: kind == e.key ? ink : hair)),
                child: Icon(e.value, size: 18, color: kind == e.key ? paper : Colors.black54),
              ),
            ),
          IconButton(tooltip: 'Chart options', visualDensity: VisualDensity.compact, onPressed: _options, icon: const Icon(Icons.tune_rounded, size: 20)),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          height: 200,
          child: LayoutBuilder(
            builder: (_, box) {
              void pick(Offset p) {
                const left = _ChartPainter.leftPad, right = 8.0;
                final w = box.maxWidth - left - right;
                final slot = w / values.length;
                final i = ((p.dx - left) / slot).floor().clamp(0, values.length - 1);
                if (i != sel) { HapticFeedback.selectionClick(); setState(() => sel = i); }
              }

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => pick(d.localPosition),
                onHorizontalDragUpdate: (d) => pick(d.localPosition),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey('$metric$kind$months'),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.easeOutCubic,
                  builder: (_, t, __) => CustomPaint(
                    size: Size.infinite,
                    painter: _ChartPainter(values: values, labels: [for (final m in ms) DateFormat(fmt).format(m)], kind: kind, money: isMoney, selected: shown, progress: t, dense: months > 6),
                  ),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _ChartPainter extends CustomPainter {
  static const leftPad = 40.0;
  final List<double> values;
  final List<String> labels;
  final String kind;
  final bool money, dense;
  final int selected;
  final double progress;
  _ChartPainter({required this.values, required this.labels, required this.kind, required this.money, required this.selected, required this.progress, required this.dense});

  void _text(Canvas c, String t, Offset at, {double size = 11, Color color = Colors.black45, FontWeight w = FontWeight.w600, TextAlign align = TextAlign.center}) {
    final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: fontFamily, fontSize: size, color: color, fontWeight: w)), textDirection: ui.TextDirection.ltr)..layout();
    final dx = align == TextAlign.right ? at.dx - tp.width : align == TextAlign.left ? at.dx : at.dx - tp.width / 2;
    tp.paint(c, Offset(dx, at.dy));
  }

  @override
  void paint(Canvas canvas, Size size) {
    const topPad = 10.0, bottomPad = 26.0, rightPad = 8.0;
    final w = size.width - leftPad - rightPad, h = size.height - topPad - bottomPad;
    final maxV = _niceMax(values.fold<double>(0, (a, b) => b > a ? b : a), money);
    final n = values.length;
    final slot = w / n;
    double yOf(double v) => topPad + h - (v / maxV) * h * progress;
    double xOf(int i) => leftPad + slot * i + slot / 2;

    // grid + y labels
    final grid = Paint()..color = Colors.black.withValues(alpha: .07)..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = topPad + h * i / 4;
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - rightPad, y), grid);
      _text(canvas, _compact(maxV * (4 - i) / 4, money), Offset(leftPad - 8, y - 7), align: TextAlign.right, size: 10.5);
    }

    if (kind == 'bar') {
      final bw = math.min(36.0, slot * .58);
      for (var i = 0; i < n; i++) {
        final top = yOf(values[i]);
        final r = RRect.fromRectAndCorners(Rect.fromLTRB(xOf(i) - bw / 2, top, xOf(i) + bw / 2, topPad + h), topLeft: const Radius.circular(9), topRight: const Radius.circular(9));
        canvas.drawRRect(r, Paint()..color = i == selected ? brand : ink.withValues(alpha: .86));
        if (i == selected) canvas.drawRRect(r, Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = 1.6);
      }
    } else {
      final pts = [for (var i = 0; i < n; i++) Offset(xOf(i), yOf(values[i]))];
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (var i = 1; i < n; i++) {
        final a = pts[i - 1], b = pts[i], mid = (a.dx + b.dx) / 2;
        path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
      }
      if (kind == 'area') {
        final area = Path.from(path)..lineTo(pts.last.dx, topPad + h)..lineTo(pts.first.dx, topPad + h)..close();
        canvas.drawPath(area, Paint()..shader = ui.Gradient.linear(Offset(0, topPad), Offset(0, topPad + h), [brand.withValues(alpha: .38), brand.withValues(alpha: .02)]));
      }
      canvas.drawPath(path, Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = 2.6..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
      for (var i = 0; i < n; i++) {
        final on = i == selected;
        if (dense && !on) continue;
        canvas.drawCircle(pts[i], on ? 8 : 4.5, Paint()..color = on ? brand : card);
        canvas.drawCircle(pts[i], on ? 8 : 4.5, Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = on ? 2.4 : 2);
      }
    }

    // x labels
    for (var i = 0; i < n; i++) {
      if (dense && i.isOdd && i != selected) continue;
      _text(canvas, labels[i], Offset(xOf(i), size.height - 18), color: i == selected ? ink : Colors.black45, w: i == selected ? FontWeight.w800 : FontWeight.w600, size: 11);
    }

    // value bubble for the selected point, kept inside the chart
    final label = _compact(values[selected], money);
    final tp = TextPainter(text: TextSpan(text: label, style: TextStyle(fontFamily: fontFamily, fontSize: 12, color: paper, fontWeight: FontWeight.w800)), textDirection: ui.TextDirection.ltr)..layout();
    final bw = tp.width + 16, bh = 24.0;
    final cx = xOf(selected).clamp(leftPad + bw / 2, size.width - rightPad - bw / 2);
    final topY = yOf(values[selected]);
    final by = (topY - bh - 12).clamp(0.0, size.height);
    final bubble = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, by + bh / 2), width: bw, height: bh), const Radius.circular(9));
    canvas.drawRRect(bubble, Paint()..color = ink);
    tp.paint(canvas, Offset(cx - tp.width / 2, by + (bh - tp.height) / 2));
  }

  @override
  bool shouldRepaint(covariant _ChartPainter o) => o.values != values || o.kind != kind || o.selected != selected || o.progress != progress || o.money != money;
}

/// Donut with the share of each part and a total in the middle.
class DonutChart extends StatelessWidget {
  final List<(String, int, Color)> parts;
  final String centre, caption;
  const DonutChart({required this.parts, required this.centre, required this.caption, super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 150,
        child: Row(children: [
          SizedBox(width: 150, height: 150, child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 700), curve: Curves.easeOutCubic,
            builder: (_, t, __) => CustomPaint(painter: _DonutPainter(parts, t), child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(centre, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -1)),
              Text(caption, style: const TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w600)),
            ]))),
          )),
          const SizedBox(width: 18),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final p in parts)
              Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: p.$3, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Expanded(child: Text(p.$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                Text('${p.$2}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              ])),
          ])),
        ]),
      );
}

class _DonutPainter extends CustomPainter {
  final List<(String, int, Color)> parts;
  final double t;
  _DonutPainter(this.parts, this.t);
  @override
  void paint(Canvas canvas, Size size) {
    final total = parts.fold<int>(0, (a, p) => a + p.$2);
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.shortestSide / 2 - 11);
    final base = Paint()..style = PaintingStyle.stroke..strokeWidth = 20..color = Colors.black.withValues(alpha: .07);
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    if (total == 0) return;
    var start = -math.pi / 2;
    for (final p in parts) {
      if (p.$2 == 0) continue;
      final sweep = p.$2 / total * math.pi * 2 * t;
      canvas.drawArc(rect, start, math.max(0, sweep - .05), false, Paint()..style = PaintingStyle.stroke..strokeWidth = 20..strokeCap = StrokeCap.round..color = p.$3);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter o) => o.t != t || o.parts != parts;
}


/// Conversion gauge: a ring filled to the current rate, with a tick at the ideal goal.
class ConversionGauge extends StatelessWidget {
  final double value, goal;
  const ConversionGauge({required this.value, required this.goal, super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 170,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 800), curve: Curves.easeOutCubic,
          builder: (_, t, __) => CustomPaint(
            painter: _GaugePainter(value / 100, goal / 100, t),
            child: Center(child: Padding(padding: const EdgeInsets.only(top: 34), child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${value.toStringAsFixed(0)}%', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1)),
              Text('Goal ${goal.toStringAsFixed(0)}% ideal', style: const TextStyle(fontSize: 12, color: Colors.black54, fontWeight: FontWeight.w600)),
            ]))),
          ),
        ),
      );
}

class _GaugePainter extends CustomPainter {
  final double v, goal, t;
  _GaugePainter(this.v, this.goal, this.t);
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height - 14);
    final r = math.min(size.width / 2 - 24, size.height - 30);
    final rect = Rect.fromCircle(center: c, radius: r);
    const start = math.pi, sweep = math.pi;
    final track = Paint()..style = PaintingStyle.stroke..strokeWidth = 18..strokeCap = StrokeCap.round..color = Colors.black.withValues(alpha: .08);
    canvas.drawArc(rect, start, sweep, false, track);
    final ok = v >= goal;
    canvas.drawArc(rect, start, sweep * v.clamp(0.0, 1.0) * t, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 18..strokeCap = StrokeCap.round..color = ok ? const Color(0xFF2F7D4F) : brand);
    final a = start + sweep * goal.clamp(0.0, 1.0);
    final p1 = c + Offset(math.cos(a), math.sin(a)) * (r - 16), p2 = c + Offset(math.cos(a), math.sin(a)) * (r + 16);
    canvas.drawLine(p1, p2, Paint()..color = ink..strokeWidth = 3..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter o) => o.v != v || o.goal != goal || o.t != t;
}
