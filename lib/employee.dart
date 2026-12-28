import 'portal/client.dart';
import 'portal/data.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'api/api_config.dart';
import 'models.dart';
import 'profile.dart';
import 'screens.dart';
import 'store.dart';
import 'theme.dart';

// ───────────── Login ─────────────
class LoginScreen extends StatefulWidget {
  final AppStore store;
  const LoginScreen(this.store, {super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController(), pw = TextEditingController();
  String? error;
  bool hide = true;

  void _go() {
    HapticFeedback.mediumImpact();
    // the client's login opens the client's side, not the staff app
    if (isDemoClient(email.text, pw.text)) {
      pw.clear();
      Navigator.push(context, MaterialPageRoute(builder: (_) => const ClientPortal()));
      return;
    }
    widget.store.login(email.text, pw.text).then((e) { if (mounted) setState(() => error = e); });
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    return Scaffold(
      backgroundColor: ink,
      body: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: h),
          child: Column(children: [
            // dark top with loud shapes
            SizedBox(
              width: double.infinity,
              height: h * .42,
              child: Stack(children: [
                Positioned(right: -70, top: -50, child: Container(width: 260, height: 260, decoration: const BoxDecoration(color: brand, shape: BoxShape.circle))),
                Positioned(right: 130, bottom: 34, child: Container(width: 22, height: 22, decoration: const BoxDecoration(color: butter, shape: BoxShape.circle))),
                Positioned(right: 22, bottom: 26, child: Container(width: 78, height: 78, decoration: BoxDecoration(border: Border.all(color: sage, width: 10), shape: BoxShape.circle))),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 20, 28, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        width: 72, height: 72, padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                        child: Image.asset('assets/logo_mark.png', fit: BoxFit.contain),
                      ),
                      const Spacer(),
                      const Text('Run the\nfloor.', style: TextStyle(color: paper, fontSize: 42, fontWeight: FontWeight.w700, height: 1, letterSpacing: -2)),
                      const SizedBox(height: 22),
                    ]),
                  ),
                ),
              ]),
            ),
            // paper sheet
            Container(
              width: double.infinity,
              constraints: BoxConstraints(minHeight: h * .58),
              padding: const EdgeInsets.fromLTRB(28, 30, 28, 28),
              decoration: const BoxDecoration(color: paper, borderRadius: BorderRadius.vertical(top: Radius.circular(36))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Sign in', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -.7)),
                const SizedBox(height: 4),
                const Text('Clock in, check the floor, stay in the loop.', style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 24),
                TextField(controller: email, keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: InputDecoration(labelText: ApiConfig.useApi ? 'Email or username' : 'Email', prefixIcon: Icon(Icons.alternate_email))),
                const SizedBox(height: 12),
                TextField(
                  controller: pw, obscureText: hide, onSubmitted: (_) => _go(),
                  decoration: InputDecoration(
                    labelText: 'Password', prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => hide = !hide)),
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Container(
                      padding: const EdgeInsets.all(12), width: double.infinity,
                      decoration: BoxDecoration(color: blush, borderRadius: BorderRadius.circular(14)),
                      child: Row(children: [const Icon(Icons.error_outline, size: 18), const SizedBox(width: 8), Expanded(child: Text(error!, style: const TextStyle(fontWeight: FontWeight.w600)))]),
                    ),
                  ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity, height: 60,
                  child: FilledButton(
                    onPressed: _go,
                    child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text('Sign in', style: TextStyle(fontSize: 15)), SizedBox(width: 10), Icon(Icons.arrow_forward_rounded)]),
                  ),
                ),
                const SizedBox(height: 22),
                Center(
                  child: TextButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ClientSignIn())),
                    icon: const Icon(Icons.storefront_outlined),
                    label: const Text('I am a client'),
                  ),
                ),
                if (!ApiConfig.useApi) Center(child: Text('Demo  ·  admin@sis.com / Admin@123  ·  user@sis.com / User@123', textAlign: TextAlign.center, style: TextStyle(color: ink.withValues(alpha: .45), fontSize: 11.5, height: 1.5))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ───────────── Employee shell ─────────────
class EmployeeShell extends StatefulWidget {
  final AppStore s;
  const EmployeeShell(this.s, {super.key});
  @override
  State<EmployeeShell> createState() => _EmployeeShellState();
}

class _EmployeeShellState extends State<EmployeeShell> {
  int i = 0;
  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final unread = s.unreadCount();
    final pages = [
      ClockScreen(s),
      MyAttendance(s),
      Scaffold(backgroundColor: Colors.transparent, appBar: bar(s, 'Announcements'), body: AnnouncementList(s)),
      NotificationsScreen(s),
    ];
    return ListenableBuilder(
      listenable: s,
      builder: (_, __) => Scaffold(
        extendBody: true,
        body: SafeArea(bottom: false, child: AnimatedSwitcher(duration: const Duration(milliseconds: 240), child: KeyedSubtree(key: ValueKey(i), child: pages[i]))),
        bottomNavigationBar: Dock(
          selected: i,
          onTap: (v) => setState(() => i = v),
          items: [
            (Icons.timer_outlined, 'Clock'),
            (Icons.calendar_month_outlined, 'History'),
            (Icons.campaign_outlined, 'News'),
            (unread > 0 ? Icons.notifications_active : Icons.notifications_none_rounded, unread > 0 ? 'Alerts $unread' : 'Alerts'),
          ],
        ),
      ),
    );
  }
}

// ───────────── Clock ─────────────
class ClockScreen extends StatefulWidget {
  final AppStore s;
  final List<Widget> extra; // extra sections for the employee overview
  const ClockScreen(this.s, {this.extra = const [], super.key});
  @override
  State<ClockScreen> createState() => _ClockScreenState();
}

class _ClockScreenState extends State<ClockScreen> {
  late final Timer timer;
  static const goal = Duration(hours: 8);

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  String two(int n) => n.toString().padLeft(2, '0');

  /// Server mode: breaks follow the office rules, so ask which one and whether it needs approval.
  Future<void> _breakSheet() async {
    final s = widget.s;
    final t = s.today;
    void say(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    if (t != null && !t.breaksAllowed) return say('Your role does not take breaks.');
    final opts = t?.options ?? const <BreakOption>[];
    if (opts.isEmpty) return say('No break is available right now.');
    final pick = await showModalBottomSheet<BreakOption>(
      context: context,
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Take a break', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -.5)),
          const SizedBox(height: 10),
          for (final o in opts)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.free_breakfast_outlined),
              title: Text(breakLabel(o.type), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(!o.needsApproval || o.approval == 'approved' ? 'Start now' : o.approval == 'pending' ? 'Waiting for approval' : 'Needs approval from a closer or floor manager'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(c, o),
            ),
        ]),
      ),
    );
    if (pick == null || !mounted) return;
    if (pick.needsApproval && pick.approval != 'approved') {
      if (pick.approval == 'pending') return say('Still waiting for approval.');
      final err = await s.requestBreakApproval(pick.type);
      return say(err ?? 'Request sent. You can start the break once it is approved.');
    }
    s.startBreak(type: pick.type);
  }

  Future<void> _confirmOut() async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Clock out for the day?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -.5)),
          const SizedBox(height: 6),
          Text(widget.s.remote ? 'End any break first.' : 'Any open break will be closed for you.', style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52), foregroundColor: ink, side: const BorderSide(color: ink, width: 1.4), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), onPressed: () => Navigator.pop(c, false), child: const Text('Not yet', style: TextStyle(fontWeight: FontWeight.w700)))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Clock out'))),
          ]),
        ]),
      ),
    );
    if (ok == true) {
      HapticFeedback.heavyImpact();
      widget.s.clockOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final a = s.todayFor(s.me!.id);
    final now = DateTime.now();
    final state = a == null ? 0 : a.clockOut != null ? 3 : a.onBreak ? 2 : 1; // 0 idle, 1 working, 2 break, 3 done
    final worked = a?.workedTime ?? Duration.zero;
    final progress = (worked.inSeconds / goal.inSeconds).clamp(0.0, 1.0);
    final ringColor = [Colors.black26, brand, butter, const Color(0xFF2F7D4F)][state];
    final label = ['READY WHEN YOU ARE', 'WORKING', 'ON BREAK', 'DAY FINISHED'][state];
    final fmt = DateFormat('h:mm a');

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(color: brand, onRefresh: () => s.refresh(quiet: false), child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 12, 20, 140), children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(DateFormat('EEEE · d MMM').format(now).toUpperCase(), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.6, color: Colors.black54)),
            const SizedBox(height: 4),
            Text('Hi, ${s.me!.name.split(' ').first}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -1.1, height: 1)),
          ])),
          InkWell(
            borderRadius: BorderRadius.circular(14), onTap: s.logout,
            child: Container(width: 44, height: 44, decoration: BoxDecoration(border: Border.all(color: ink, width: 1.4), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.logout_rounded, size: 20)),
          ),
        ]),
        const SizedBox(height: 22),
        // ring
        Center(
          child: SizedBox(
            width: 270, height: 270,
            child: CustomPaint(
              painter: RingPainter(progress: progress, color: ringColor, idle: state == 0, pulse: state == 2 ? (now.second % 2 == 0) : false),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.6, color: state == 0 ? Colors.black45 : ink)),
                  const SizedBox(height: 8),
                  if (a == null)
                    Text(DateFormat('h:mm').format(now), style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w700, letterSpacing: -2, height: 1))
                  else
                    Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('${two(worked.inHours)}:${two(worked.inMinutes % 60)}', style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w700, letterSpacing: -2, height: 1)),
                      Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text(two(worked.inSeconds % 60), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black45))),
                    ]),
                  const SizedBox(height: 8),
                  Text(a == null ? DateFormat('a').format(now) : 'of ${goal.inHours}h goal', style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        // actions
        if (state == 0 && s.remote && s.today != null && !s.today!.windowOpen)
          Tile(color: butter, child: Row(children: [
            const Icon(Icons.lock_clock_outlined, size: 26), const SizedBox(width: 12),
            Expanded(child: Text(s.today!.windowMessage.isNotEmpty ? s.today!.windowMessage : 'Clock in is closed right now.', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
          ]))
        else if (state == 0)
          _big('Clock in', Icons.arrow_forward_rounded, brand, ink, () { HapticFeedback.heavyImpact(); s.clockIn(); })
        else if (state == 1)
          Row(children: [
            Expanded(child: _big('Break', Icons.free_breakfast_outlined, butter, ink, () { HapticFeedback.mediumImpact(); s.remote ? _breakSheet() : s.startBreak(); }, border: true)),
            const SizedBox(width: 10),
            Expanded(child: _big('Clock out', Icons.logout_rounded, ink, paper, _confirmOut)),
          ])
        else if (state == 2) ...[
          _big('End break  ·  ${two(a!.breaks.last.duration.inMinutes)}:${two(a.breaks.last.duration.inSeconds % 60)}', Icons.play_arrow_rounded, butter, ink, () { HapticFeedback.mediumImpact(); s.endBreak(); }, border: true),
          const SizedBox(height: 10),
          _big('Clock out', Icons.logout_rounded, ink, paper, _confirmOut),
        ] else
          Tile(color: sage, child: Row(children: [const Icon(Icons.check_circle_outline, size: 26), const SizedBox(width: 12), Expanded(child: Text('Nice work. You logged ${fmtDur(worked)} today.', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)))])),
        // timeline
        if (a != null) ...[
          const SectionTitle('Today'),
          _row(Icons.login_rounded, 'Clocked in', fmt.format(a.clockIn)),
          for (var n = 0; n < a.breaks.length; n++)
            _row(Icons.free_breakfast_outlined, a.breaks[n].type.isEmpty ? 'Break ${n + 1}' : a.breaks[n].label, '${fmt.format(a.breaks[n].start)} – ${a.breaks[n].end == null ? 'now' : fmt.format(a.breaks[n].end!)}  ·  ${fmtDur(a.breaks[n].duration)}'),
          if (a.clockOut != null) _row(Icons.logout_rounded, 'Clocked out', fmt.format(a.clockOut!)),
          _row(Icons.timelapse_rounded, 'Total break', fmtDur(a.breakTime)),
        ],
        ...widget.extra,
      ])),
    );
  }

  Widget _big(String t, IconData i, Color bg, Color fg, VoidCallback f, {bool border = false}) => SizedBox(
        height: 58, width: double.infinity,
        child: Material(
          color: bg, borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22), onTap: f,
            child: Ink(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: border || bg == brand ? Border.all(color: ink, width: 1.5) : null),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 15, letterSpacing: -.1))),
                const SizedBox(width: 10),
                Icon(i, color: fg),
              ]),
            ),
          ),
        ),
      );

  Widget _row(IconData i, String l, String v) => Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(children: [Icon(i, size: 20, color: Colors.black54), const SizedBox(width: 12), Expanded(child: Text(l, style: const TextStyle(fontWeight: FontWeight.w600))), Flexible(child: Text(v, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700)))]),
        ),
        const Divider(),
      ]);
}

class RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final bool idle, pulse;
  RingPainter({required this.progress, required this.color, required this.idle, required this.pulse});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const stroke = 18.0;
    final r = size.width / 2 - stroke;
    final rect = Rect.fromCircle(center: c, radius: r);
    // soft disc behind
    canvas.drawCircle(c, r - stroke / 2 - 4, Paint()..color = card);
    // tick marks
    final tick = Paint()..color = ink.withValues(alpha: .18)..strokeWidth = 2..strokeCap = StrokeCap.round;
    for (var i = 0; i < 60; i++) {
      final ang = i / 60 * 2 * math.pi - math.pi / 2;
      final len = i % 5 == 0 ? 9.0 : 4.0;
      final o = r + stroke / 2 + 8;
      canvas.drawLine(Offset(c.dx + math.cos(ang) * o, c.dy + math.sin(ang) * o), Offset(c.dx + math.cos(ang) * (o + len), c.dy + math.sin(ang) * (o + len)), tick);
    }
    // track
    canvas.drawArc(rect, 0, 2 * math.pi, false, Paint()..style = PaintingStyle.stroke..strokeWidth = stroke..color = ink.withValues(alpha: .08));
    if (idle) {
      // dashed idle ring
      final dash = Paint()..style = PaintingStyle.stroke..strokeWidth = 4..strokeCap = StrokeCap.round..color = Colors.black26;
      for (var i = 0; i < 48; i++) {
        canvas.drawArc(rect, i / 48 * 2 * math.pi, .06, false, dash);
      }
      return;
    }
    final sweep = (progress <= 0 ? 0.004 : progress) * 2 * math.pi;
    canvas.drawArc(rect, -math.pi / 2, sweep, false, Paint()..style = PaintingStyle.stroke..strokeWidth = stroke..strokeCap = StrokeCap.round..color = color);
    // outline for contrast
    canvas.drawArc(rect.inflate(stroke / 2), -math.pi / 2, sweep, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = ink);
    canvas.drawArc(rect.deflate(stroke / 2), -math.pi / 2, sweep, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = ink);
    // head dot
    final ang = -math.pi / 2 + sweep;
    final head = Offset(c.dx + math.cos(ang) * r, c.dy + math.sin(ang) * r);
    canvas.drawCircle(head, pulse ? 9 : 7, Paint()..color = ink);
    canvas.drawCircle(head, 3.5, Paint()..color = paper);
  }

  @override
  bool shouldRepaint(covariant RingPainter old) => true;
}

// ───────────── History & alerts ─────────────
class MyAttendance extends StatelessWidget {
  final AppStore s;
  const MyAttendance(this.s, {super.key});
  @override
  Widget build(BuildContext context) {
    final mine = s.attendance.where((a) => a.userId == s.me!.id).toList().reversed.toList();
    final totalWorked = mine.fold(Duration.zero, (x, a) => x + a.workedTime);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: bar(s, 'History', extra: [IconButton(tooltip: 'Copy as CSV', icon: const Icon(Icons.file_download_outlined), onPressed: () => copyCsv(context, 'Attendance', attendanceRows(s, mine.reversed)))]),
      body: mine.isEmpty
          ? const EmptyState(Icons.calendar_month_outlined, 'No attendance yet.\nClock in to start your record.')
          : RefreshIndicator(color: brand, onRefresh: () => s.refresh(quiet: false), child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 4, 16, 140), children: [
              Row(children: [
                Expanded(child: Tile(color: butter, padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('DAYS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)), const SizedBox(height: 10), CountText(mine.length, size: 32)]))),
                const SizedBox(width: 10),
                Expanded(child: Tile(color: ink, padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('HOURS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: Colors.white54)), const SizedBox(height: 10), CountText(totalWorked.inHours, size: 32, color: paper)]))),
              ]),
              const SizedBox(height: 8),
              for (final a in mine) AttendanceTile(a, name: DateFormat('EEEE').format(a.clockIn)),
            ])),
    );
  }
}

class NotificationsScreen extends StatelessWidget {
  final AppStore s;
  const NotificationsScreen(this.s, {super.key});
  @override
  Widget build(BuildContext context) {
    final list = s.myNotifications();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: bar(s, 'Alerts', extra: [TextButton(onPressed: s.markAllRead, child: const Text('Read all', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))]),
      body: list.isEmpty
          ? const EmptyState(Icons.notifications_none_rounded, 'No notifications yet.')
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 140), children: [
              for (final n in list)
                FadeIn(index: list.indexOf(n), child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  decoration: BoxDecoration(color: n.readBy.contains(s.me!.id) ? card : const Color(0xFFFFF1E6), borderRadius: BorderRadius.circular(18), border: Border.all(color: n.readBy.contains(s.me!.id) ? hair : brand.withValues(alpha: .35))),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(width: 10, height: 10, margin: const EdgeInsets.only(top: 7, right: 14), decoration: BoxDecoration(color: n.readBy.contains(s.me!.id) ? Colors.transparent : brand, shape: BoxShape.circle, border: Border.all(color: n.readBy.contains(s.me!.id) ? Colors.black26 : brand, width: 1.5))),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(n.title, style: TextStyle(fontWeight: n.readBy.contains(s.me!.id) ? FontWeight.w600 : FontWeight.w800, fontSize: 16.5, letterSpacing: -.3)),
                        if (n.body.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(n.body, style: const TextStyle(color: Colors.black54))),
                        const SizedBox(height: 6),
                        Text(DateFormat('d MMM · h:mm a').format(n.createdAt).toUpperCase(), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: Colors.black38)),
                      ])),
                    ]),
                  ),
                )),
            ]),
    );
  }
}
