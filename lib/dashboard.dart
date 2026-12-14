import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'charts.dart';
import 'crm_store.dart';
import 'store.dart';
import 'theme.dart';

const _sectionNames = {
  'target': ('Monthly target & revenue', Icons.flag_outlined),
  'stats': ('Deals, average deal, conversion', Icons.pie_chart_outline_rounded),
  'people': ('Leads and people', Icons.groups_outlined),
  'conversion': ('Conversion rate', Icons.speed_rounded),
  'floor': ('On the floor today', Icons.how_to_reg_outlined),
  'team': ('Closers and their teams', Icons.groups_2_outlined),
  'chart1': ('Chart 1', Icons.area_chart_rounded),
  'chart2': ('Chart 2', Icons.bar_chart_rounded),
  'leaders': ('Leaderboard', Icons.emoji_events_outlined),
  'recent': ('Recent deals', Icons.handshake_outlined),
  'announce': ('Announcements', Icons.campaign_outlined),
};

/// True while the dashboard layout editor is open, so the back button can close it first.
final ValueNotifier<bool> dashEditing = ValueNotifier(false);

class DashboardScreen extends StatefulWidget {
  final AppStore s;
  final CrmStore crm;
  final void Function(String page) go;
  const DashboardScreen(this.s, this.crm, this.go, {super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool editing = false;

  @override
  void initState() {
    super.initState();
    dashEditing.addListener(_sync);
  }

  void _sync() {
    if (mounted && editing != dashEditing.value) setState(() => editing = dashEditing.value);
  }

  @override
  void dispose() {
    dashEditing.removeListener(_sync);
    dashEditing.value = false;
    super.dispose();
  }
  AppStore get s => widget.s;
  CrmStore get crm => widget.crm;
  void Function(String) get go => widget.go;

  Widget _roundBtn(IconData i, VoidCallback f, {bool dark = false}) => InkWell(
        borderRadius: BorderRadius.circular(14), onTap: f,
        child: Container(width: 44, height: 44, decoration: BoxDecoration(color: dark ? ink : Colors.transparent, border: Border.all(color: ink, width: 1.4), borderRadius: BorderRadius.circular(14)), child: Icon(i, color: dark ? paper : ink)),
      );

  Widget _arrange() {
    final order = crm.dashOrder;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ReorderableListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        header: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _roundBtn(Icons.menu_rounded, () => shellKey.currentState?.openDrawer()),
              const Spacer(),
              TextButton(onPressed: () { HapticFeedback.selectionClick(); crm.resetDash(); }, child: const Text('Reset', style: TextStyle(color: ink, fontWeight: FontWeight.w700))),
              const SizedBox(width: 6),
              FilledButton(onPressed: () => dashEditing.value = false, child: const Text('Done')),
            ]),
            const SizedBox(height: 20),
            const Text('Arrange your\ndashboard', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.05, letterSpacing: -1.2)),
            const SizedBox(height: 8),
            const Text('You can also press and hold any block on the dashboard and drag it where you want. Here, tap the eye to hide or show a block.', style: TextStyle(color: Colors.black54, height: 1.35)),
          ]),
        ),
        onReorderItem: (o, n) {
          HapticFeedback.mediumImpact();
          final l = [...order];
          l.insert(n, l.removeAt(o));
          crm.setDashOrder(l);
        },
        proxyDecorator: (child, _, anim) => Material(color: Colors.transparent, elevation: 0, child: Transform.scale(scale: 1.03, child: child)),
        children: [
          for (final id in order)
            Container(
              key: ValueKey(id),
              margin: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(color: crm.dashHidden.contains(id) ? Colors.transparent : card, borderRadius: BorderRadius.circular(18), border: Border.all(color: crm.dashHidden.contains(id) ? hair : ink.withValues(alpha: .35), width: 1.2)),
              child: ListTile(
                contentPadding: const EdgeInsets.only(left: 14, right: 4),
                leading: Icon(_sectionNames[id]!.$2, color: crm.dashHidden.contains(id) ? Colors.black26 : ink),
                title: Text(_sectionNames[id]!.$1, style: TextStyle(fontWeight: FontWeight.w700, color: crm.dashHidden.contains(id) ? Colors.black38 : ink)),
                subtitle: crm.dashHidden.contains(id) ? const Text('Hidden') : null,
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(onPressed: () { HapticFeedback.selectionClick(); crm.toggleDash(id); }, icon: Icon(crm.dashHidden.contains(id) ? Icons.visibility_off_outlined : Icons.visibility_outlined)),
                  ReorderableDragStartListener(index: order.indexOf(id), child: const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.drag_indicator_rounded, color: Colors.black45))),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (editing) return _arrange();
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
    final thisMonth = crm.revenueInMonth(DateTime(now.year, now.month, 1));
    final pct = crm.monthlyTarget == 0 ? 0.0 : (thisMonth / crm.monthlyTarget).clamp(0.0, 1.0);

    Widget section(String id) {
      switch (id) {
        case 'target':
          return IntrinsicHeight(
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
          );
        case 'stats':
          final m0 = DateTime(now.year, now.month, 1), m1 = DateTime(now.year, now.month - 1, 1);
          final d0 = crm.dealsInMonth(m0).toDouble(), d1 = crm.dealsInMonth(m1).toDouble();
          final a0 = d0 == 0 ? 0.0 : crm.revenueInMonth(m0) / d0, a1 = d1 == 0 ? 0.0 : crm.revenueInMonth(m1) / d1;
          return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _stat('DEALS CLOSED', d0, sage, delta: _pct(d0, d1))),
            const SizedBox(width: 10),
            Expanded(child: _stat('AVG DEAL', a0, butter, isMoney: true, delta: _pct(a0, a1))),
            const SizedBox(width: 10),
            Expanded(child: _stat('CONVERSION', crm.conversion, blush, suffix: '%')),
          ]));
        case 'conversion':
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionTitle('Conversion rate'),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(24), border: Border.all(color: hair)),
              child: Column(children: [
                ConversionGauge(value: crm.conversion, goal: 45),
                const Padding(padding: EdgeInsets.only(bottom: 6), child: Text('Closed deals as a share of leads handed to closers', style: TextStyle(fontSize: 12, color: Colors.black45))),
              ]),
            ),
          ]);
        case 'team':
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionTitle('Closers and their teams'),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(24), border: Border.all(color: hair)),
              child: Column(children: [
                const Row(children: [
                  Expanded(flex: 5, child: Text('NAME', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1, color: Colors.black45))),
                  Expanded(flex: 2, child: Text('TRANSFERS', textAlign: TextAlign.right, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .6, color: Colors.black45))),
                  Expanded(flex: 2, child: Text('SALES', textAlign: TextAlign.right, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .6, color: Colors.black45))),
                  Expanded(flex: 3, child: Text('REVENUE', textAlign: TextAlign.right, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .6, color: Colors.black45))),
                ]),
                const Divider(height: 14),
                if (board.isEmpty) const Padding(padding: EdgeInsets.all(18), child: Text('No team members yet.', style: TextStyle(color: Colors.black45))),
                for (final r in board)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(children: [
                      Expanded(flex: 5, child: Row(children: [
                        Avatar('${r['name']}', size: 30),
                        const SizedBox(width: 8),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${r['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                          Text('${r['role'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.black45)),
                        ])),
                      ])),
                      Expanded(flex: 2, child: Text('${(r['transfers'] as num).round()}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600))),
                      Expanded(flex: 2, child: Text('${r['deals']}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600))),
                      Expanded(flex: 3, child: Text(money(r['revenue']), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
                    ]),
                  ),
              ]),
            ),
          ]);
        case 'people':
          return Row(children: [
            Expanded(child: Tile(color: sky, onTap: () => go('leads'), padding: const EdgeInsets.all(16), child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('LEADS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)), const SizedBox(height: 10), CountText(crm.list('leads').length, size: 24)])),
              const Icon(Icons.arrow_outward, size: 20),
            ]))),
            const SizedBox(width: 10),
            Expanded(child: Tile(color: card, onTap: () => go('users'), padding: const EdgeInsets.all(16), child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('PEOPLE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)), const SizedBox(height: 10), CountText(s.users.length, size: 24)])),
              const Icon(Icons.arrow_outward, size: 20),
            ]))),
          ]);
        case 'floor':
          final donut = '${crm.charts['floor']?['kind']}' == 'donut';
          final parts = <(String, int, Color)>[('Working', working, const Color(0xFF2F7D4F)), ('Break', onBreak, brand), ('Finished', done, ink), ('Absent', absent, Colors.black26)];
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionTitle('On the floor today', trailing: SegmentedButton<bool>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: const [ButtonSegment(value: false, icon: Icon(Icons.horizontal_split_rounded, size: 18)), ButtonSegment(value: true, icon: Icon(Icons.donut_large_rounded, size: 18))],
              selected: {donut},
              onSelectionChanged: (v) => crm.setChart('floor', kind: v.first ? 'donut' : 'bar'),
            )),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(24), border: Border.all(color: hair)),
              child: donut
                  ? Column(children: [
                      DonutChart(parts: parts, centre: '$present', caption: 'of $emps in'),
                      Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => go('attendance'), child: const Text('Details →', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
                          _seg(working, const Color(0xFF2F7D4F)), _seg(onBreak, brand), _seg(done, ink), _seg(absent, Colors.black12),
                        ])),
                      ),
                      const SizedBox(height: 12),
                      Wrap(spacing: 16, runSpacing: 6, children: [
                        _legend('Working', working, const Color(0xFF2F7D4F)), _legend('Break', onBreak, brand), _legend('Finished', done, ink), _legend('Absent', absent, Colors.black26),
                      ]),
                    ]),
            ),
          ]);
        case 'chart1':
        case 'chart2':
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionTitle(id == 'chart1' ? 'Trend' : 'Second chart'),
            TrendChart(crm, id),
          ]);
        case 'leaders':
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionTitle('Leaderboard', trailing: TextButton(onPressed: () => go('history'), child: const Text('Full report →', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))),
            if (board.isEmpty) const EmptyState(Icons.emoji_events_outlined, 'No team members yet.'),
            for (var i = 0; i < board.length && i < 5; i++)
              Column(children: [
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
                      Text('${board[i]['deals']} ${board[i]['deals'] == 1 ? 'deal' : 'deals'}', style: const TextStyle(fontSize: 11.5, color: Colors.black54)),
                    ]),
                  ]),
                ),
                const Divider(),
              ]),
          ]);
        case 'recent':
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
          ]);
        default:
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
          ]);
      }
    }

    final shown = [for (final id in crm.dashOrder) if (!crm.dashHidden.contains(id)) id];
    const gapped = {'target', 'stats', 'people'};

    final header = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        _roundBtn(Icons.menu_rounded, () => shellKey.currentState?.openDrawer()),
        const Spacer(),
        _roundBtn(Icons.dashboard_customize_outlined, () { HapticFeedback.selectionClick(); dashEditing.value = true; }),
        const SizedBox(width: 8),
        _roundBtn(Icons.notifications_none_rounded, () => go('notifications')),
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
          ]),
        ),
      ),
      const SizedBox(height: 18),
      if (shown.isEmpty) const EmptyState(Icons.dashboard_customize_outlined, 'Every block is hidden.\nTap the layout button at the top to bring them back.'),
    ]);

    // Press and hold any block, then drag it to where it should sit.
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ReorderableListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        buildDefaultDragHandles: false,
        header: header,
        onReorderStart: (_) => HapticFeedback.mediumImpact(),
        proxyDecorator: (child, _, anim) => Material(
          color: Colors.transparent,
          elevation: 0,
          child: Transform.scale(scale: 1.025, child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), boxShadow: [BoxShadow(color: ink.withValues(alpha: .22), blurRadius: 26, offset: const Offset(0, 12))]), child: child)),
        ),
        onReorderItem: (o, n) {
          HapticFeedback.selectionClick();
          final l = [...shown];
          l.insert(n, l.removeAt(o));
          crm.setDashOrder([...l, ...crm.dashOrder.where(crm.dashHidden.contains)]);
        },
        children: [
          for (var i = 0; i < shown.length; i++)
            ReorderableDelayedDragStartListener(
              key: ValueKey('blk${shown[i]}'),
              index: i,
              child: Padding(
                padding: EdgeInsets.only(top: i > 0 && gapped.contains(shown[i]) ? 10 : 0),
                child: Reveal(i + 1, section(shown[i])),
              ),
            ),
        ],
      ),
    );
  }

  /// Percent change against last month (+100 when there was nothing last month).
  double _pct(double now, double before) => before == 0 ? (now == 0 ? 0 : 100) : (now - before) / before * 100;

  Widget _stat(String label, num v, Color c, {bool isMoney = false, String? suffix, double? delta}) => Tile(
        color: c, padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, maxLines: 1, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1)),
          const SizedBox(height: 14),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: CountText(v, isMoney: isMoney, suffix: suffix, size: 20)),
          if (delta != null) Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(delta >= 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 13),
                const SizedBox(width: 2),
                Text('${delta.abs().toStringAsFixed(0)}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              ]),
              const Text('vs last month', maxLines: 1, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.black54)),
            ]),
          ),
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
