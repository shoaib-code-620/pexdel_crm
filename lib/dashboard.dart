import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'crm_store.dart';
import 'store.dart';
import 'theme.dart';

class DashboardScreen extends StatelessWidget {
  final AppStore s;
  final CrmStore crm;
  final void Function(String page) go;
  const DashboardScreen(this.s, this.crm, this.go, {super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final greet = now.hour < 12 ? 'Good morning' : now.hour < 18 ? 'Good afternoon' : 'Good evening';
    final emps = s.users.where((u) => !u.isAdmin && u.active).length;
    final today = s.attendance.where((a) => a.date == dayKey(now)).toList();
    final present = today.length;
    final working = today.where((a) => a.clockOut == null && !a.onBreak).length;
    final onBreak = today.where((a) => a.onBreak).length;
    final done = today.where((a) => a.clockOut != null).length;
    final absent = (emps - present).clamp(0, 9999);
    final board = crm.leaderboard();
    final topRev = board.isEmpty ? 1.0 : (board.first['revenue'] as double).clamp(1.0, double.infinity);
    final months = [for (var i = 5; i >= 0; i--) DateTime(now.year, now.month - i, 1)];
    final series = [for (final m in months) crm.revenueInMonth(m)];
    final thisMonth = crm.revenueInMonth(DateTime(now.year, now.month, 1));
    final pct = crm.monthlyTarget == 0 ? 0.0 : (thisMonth / crm.monthlyTarget).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
        Row(children: [
          InkWell(
            borderRadius: BorderRadius.circular(14), onTap: () => shellKey.currentState?.openDrawer(),
            child: Container(width: 44, height: 44, decoration: BoxDecoration(border: Border.all(color: ink, width: 1.4), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.menu_rounded)),
          ),
          const Spacer(),
          InkWell(
            borderRadius: BorderRadius.circular(14), onTap: () => go('notifications'),
            child: Container(width: 44, height: 44, decoration: BoxDecoration(border: Border.all(color: ink, width: 1.4), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.notifications_none_rounded)),
          ),
        ]),
        const SizedBox(height: 22),
        Reveal(0, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(DateFormat('EEEE · d MMMM').format(now).toUpperCase(), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.6, color: Colors.black54)),
          const SizedBox(height: 8),
          Text('$greet,\n${s.me!.name}.', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.05, letterSpacing: -1.2)),
        ])),
        const SizedBox(height: 18),
        SizedBox(
          height: 42,
          child: ShaderMask(
            shaderCallback: (r) => const LinearGradient(colors: [Colors.black, Colors.black, Colors.transparent], stops: [0, .88, 1]).createShader(r),
            blendMode: BlendMode.dstIn,
            child: ListView(scrollDirection: Axis.horizontal, children: [
            _pill(Icons.add, 'Deal', () => go('deals'), filled: true),
            _pill(Icons.add, 'Lead', () => go('leads')),
            _pill(Icons.add, 'Signup', () => go('viewrec')),
            _pill(Icons.campaign_outlined, 'Announce', () => go('announcements')),
            _pill(Icons.person_add_alt, 'User', () => go('users')),
          ])),
        ),
        const SizedBox(height: 18),
        // ── bento
        Reveal(1, IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(flex: 11, child: Tile(
              color: brand, onTap: () => go('settings'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('MONTHLY TARGET', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
                const SizedBox(height: 22),
                CountText((pct * 100).round(), suffix: '%', size: 44),
                const SizedBox(height: 16),
                ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: pct, minHeight: 8, backgroundColor: ink.withValues(alpha: .18), valueColor: const AlwaysStoppedAnimation(ink))),
                const SizedBox(height: 8),
                Text('${money(thisMonth)} of ${money(crm.monthlyTarget)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ]),
            )),
            const SizedBox(width: 10),
            Expanded(flex: 9, child: Tile(
              color: ink, onTap: () => go('history'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('REVENUE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: Colors.white54)),
                const Spacer(),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: CountText(crm.revenue, isMoney: true, size: 26, color: paper)),
                const SizedBox(height: 6),
                const Text('all time, closed deals', style: TextStyle(fontSize: 11.5, color: Colors.white54)),
              ]),
            )),
          ]),
        )),
        const SizedBox(height: 10),
        Reveal(2, Row(children: [
          Expanded(child: _stat('DEALS CLOSED', crm.dealsClosed, sage)),
          const SizedBox(width: 10),
          Expanded(child: _stat('AVG DEAL', crm.avgDeal, butter, isMoney: true)),
          const SizedBox(width: 10),
          Expanded(child: _stat('CONVERSION', crm.conversion, blush, suffix: '%')),
        ])),
        const SizedBox(height: 10),
        Reveal(3, Row(children: [
          Expanded(child: Tile(color: sky, onTap: () => go('leads'), padding: const EdgeInsets.all(16), child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('LEADS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)), const SizedBox(height: 10), CountText(crm.list('leads').length, size: 24)])),
            const Icon(Icons.arrow_outward, size: 20),
          ]))),
          const SizedBox(width: 10),
          Expanded(child: Tile(color: card, onTap: () => go('users'), padding: const EdgeInsets.all(16), child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('PEOPLE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)), const SizedBox(height: 10), CountText(s.users.length, size: 24)])),
            const Icon(Icons.arrow_outward, size: 20),
          ]))),
        ])),
        // ── attendance
        const SectionTitle('On the floor today'),
        Reveal(4, Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(24), border: Border.all(color: hair)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              CountText(present, size: 32),
              Padding(padding: const EdgeInsets.only(left: 8, bottom: 5), child: Text('of $emps in', style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600))),
              const Spacer(),
              TextButton(onPressed: () => go('attendance'), child: const Text('Details →', style: TextStyle(color: ink, fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(height: 16, child: Row(children: [
                _seg(working, const Color(0xFF2F7D4F)),
                _seg(onBreak, brand),
                _seg(done, ink),
                _seg(absent, Colors.black12),
              ])),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 16, runSpacing: 6, children: [
              _legend('Working', working, const Color(0xFF2F7D4F)),
              _legend('Break', onBreak, brand),
              _legend('Finished', done, ink),
              _legend('Absent', absent, Colors.black26),
            ]),
          ]),
        )),
        // ── trend
        const SectionTitle('Sales, six months'),
        Reveal(5, Container(
          padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(24), border: Border.all(color: hair)),
          child: SizedBox(height: 190, child: CustomPaint(painter: LinePainter(series, [for (final m in months) DateFormat('MMM').format(m)]), size: Size.infinite)),
        )),
        // ── leaderboard
        SectionTitle('Leaderboard', trailing: TextButton(onPressed: () => go('history'), child: const Text('Full report →', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))),
        if (board.isEmpty) const EmptyState(Icons.emoji_events_outlined, 'No team members yet.'),
        for (var i = 0; i < board.length && i < 5; i++)
          Reveal(6 + i, Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                SizedBox(width: 44, child: Text((i + 1).toString().padLeft(2, '0'), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -.8, color: i == 0 ? brand : ink.withValues(alpha: .28)))),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${board[i]['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 6),
                  ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: ((board[i]['revenue'] as double) / topRev).clamp(0.0, 1.0), minHeight: 4, backgroundColor: Colors.black12, valueColor: AlwaysStoppedAnimation(i == 0 ? brand : ink))),
                ])),
                const SizedBox(width: 14),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(money(board[i]['revenue']), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  Text('${board[i]['deals']} deals', style: const TextStyle(fontSize: 11.5, color: Colors.black54)),
                ]),
              ]),
            ),
            const Divider(),
          ])),
        // ── recent deals
        SectionTitle('Recent deals', trailing: TextButton(onPressed: () => go('deals'), child: const Text('All deals →', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))),
        if (crm.deals.isEmpty) const EmptyState(Icons.handshake_outlined, 'No deals yet.'),
        for (final d in crm.deals.take(4))
          Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${d['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 2),
                  Text('${d['closed_by'] ?? ''}', style: const TextStyle(color: Colors.black54, fontSize: 12.5)),
                ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(money(d['value'] is num ? d['value'] : 0), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 4),
                  StatusChip('${d['status']}'),
                ]),
              ]),
            ),
            const Divider(),
          ]),
        // ── announcements
        SectionTitle('Announcements', trailing: TextButton(onPressed: () => go('announcements'), child: const Text('Manage →', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))),
        if (s.announcements.isEmpty) const EmptyState(Icons.campaign_outlined, 'Nothing announced yet.'),
        for (final a in s.announcements.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Tile(color: butter, padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, letterSpacing: -.2)),
              if (a.body.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(a.body, maxLines: 3, overflow: TextOverflow.ellipsis)),
              const SizedBox(height: 8),
              Text(DateFormat('d MMM · h:mm a').format(a.createdAt).toUpperCase(), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: Colors.black54)),
            ])),
          ),
      ]),
    );
  }

  Widget _stat(String label, num v, Color c, {bool isMoney = false, String? suffix}) => Tile(
        color: c, padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, maxLines: 1, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1)),
          const SizedBox(height: 14),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: CountText(v, isMoney: isMoney, suffix: suffix, size: 20)),
        ]),
      );

  Widget _pill(IconData i, String t, VoidCallback f, {bool filled = false}) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: InkWell(
          borderRadius: BorderRadius.circular(30), onTap: f,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: filled ? ink : Colors.transparent, borderRadius: BorderRadius.circular(30), border: Border.all(color: ink, width: 1.3)),
            child: Row(children: [Icon(i, size: 18, color: filled ? paper : ink), const SizedBox(width: 6), Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: filled ? paper : ink))]),
          ),
        ),
      );

  Widget _seg(int n, Color c) => n == 0 ? const SizedBox() : Expanded(flex: n, child: Container(color: c, margin: const EdgeInsets.only(right: 2)));

  Widget _legend(String t, int n, Color c) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text('$t $n', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
      ]);
}

/// Smooth line with dots; last point is highlighted and labelled.
class LinePainter extends CustomPainter {
  final List<double> v;
  final List<String> labels;
  LinePainter(this.v, this.labels);

  @override
  void paint(Canvas canvas, Size size) {
    const topPad = 26.0, bottomPad = 24.0, side = 24.0;
    final h = size.height - topPad - bottomPad;
    final maxV = v.fold<double>(0, (a, b) => b > a ? b : a);
    final top = maxV == 0 ? 1.0 : maxV;
    final stepX = (size.width - side * 2) / (v.length - 1);
    Offset p(int i) => Offset(side + stepX * i, topPad + h - (v[i] / top) * h);

    final grid = Paint()..color = Colors.black.withValues(alpha: .08)..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = topPad + h * i / 3;
      for (double x = side; x < size.width - side; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(x + 3, y), grid);
      }
    }

    final path = Path()..moveTo(p(0).dx, p(0).dy);
    for (var i = 1; i < v.length; i++) {
      final a = p(i - 1), b = p(i);
      final mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final area = Path.from(path)..lineTo(p(v.length - 1).dx, topPad + h)..lineTo(p(0).dx, topPad + h)..close();
    canvas.drawPath(area, Paint()..color = brand.withValues(alpha: .13));
    canvas.drawPath(path, Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = 2.6..strokeCap = StrokeCap.round);

    for (var i = 0; i < v.length; i++) {
      final last = i == v.length - 1;
      canvas.drawCircle(p(i), last ? 8 : 4.5, Paint()..color = last ? brand : card);
      canvas.drawCircle(p(i), last ? 8 : 4.5, Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = last ? 2.4 : 2);
      _text(canvas, labels[i], Offset(p(i).dx, size.height - 16), 11, last ? ink : Colors.black45, last ? FontWeight.w800 : FontWeight.w600);
    }
    _text(canvas, money(v.last), Offset(p(v.length - 1).dx - 6, p(v.length - 1).dy - 24), 12.5, ink, FontWeight.w800);
  }

  void _text(Canvas c, String t, Offset center, double size, Color col, FontWeight w) {
    final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: fontFamily, fontSize: size, color: col, fontWeight: w)), textDirection: ui.TextDirection.ltr)..layout();
    tp.paint(c, center - Offset(tp.width / 2, 0));
  }

  @override
  bool shouldRepaint(covariant LinePainter old) => old.v != v;
}
