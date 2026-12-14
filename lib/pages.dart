import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'charts.dart';
import 'crm_store.dart';
import 'models.dart';
import 'store.dart';
import 'theme.dart';

// ───────────── Sales history ─────────────
class SalesHistoryScreen extends StatefulWidget {
  final CrmStore crm;
  const SalesHistoryScreen(this.crm, {super.key});
  @override
  State<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends State<SalesHistoryScreen> {
  late DateTime month = DateTime(DateTime.now().year, DateTime.now().month, 1);
  @override
  Widget build(BuildContext context) {
    final rows = widget.crm.leaderboard(month: month);
    final totalRev = rows.fold<double>(0, (a, r) => a + (r['revenue'] as double));
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, 'Sales History'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Row(children: [
          IconButton.filledTonal(onPressed: () => setState(() => month = DateTime(month.year, month.month - 1, 1)), icon: const Icon(Icons.chevron_left)),
          Expanded(child: Center(child: Text(DateFormat('MMMM yyyy').format(month), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)))),
          IconButton.filledTonal(onPressed: () => setState(() => month = DateTime(month.year, month.month + 1, 1)), icon: const Icon(Icons.chevron_right)),
        ]),
        const SizedBox(height: 8),
        HeroCard(child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Team revenue', style: TextStyle(color: Colors.white.withValues(alpha: .7), fontSize: 12)),
            Text(money(totalRev), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
          ])),
          Text('${rows.fold<int>(0, (a, r) => a + (r['deals'] as int))} sales', style: const TextStyle(color: brand, fontWeight: FontWeight.w800, fontSize: 16)),
        ])),
        const SectionTitle('Team trend'),
        TrendChart(widget.crm, 'history'),
        const SectionTitle('Agent ranking'),
        if (rows.isEmpty) const EmptyState(Icons.leaderboard_outlined, 'No team members.'),
        for (var i = 0; i < rows.length; i++)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                Row(children: [
                  CircleAvatar(radius: 16, backgroundColor: i == 0 ? brand : Colors.black12, child: Text('${i + 1}', style: TextStyle(fontWeight: FontWeight.w800, color: i == 0 ? Colors.white : ink, fontSize: 13))),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${rows[i]['name']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text(money(rows[i]['revenue']), style: const TextStyle(fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (rows[i]['goal'] as num) == 0 ? 0 : ((rows[i]['revenue'] as double) / (rows[i]['goal'] as num)).clamp(0.0, 1.0).toDouble(),
                    minHeight: 7, backgroundColor: Colors.black12, valueColor: const AlwaysStoppedAnimation(brandDeep),
                  ),
                ),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('Goal ${money(rows[i]['goal'])}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  Text('Transfers ${(rows[i]['transfers'] as num).round()}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  Text('Sales ${rows[i]['deals']}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  Text('Conv ${(rows[i]['conv'] as num).round()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
              ]),
            ),
          ),
      ]),
    );
  }
}

// ───────────── Wallet / payslip ─────────────
class WalletScreen extends StatefulWidget {
  final AppStore s;
  const WalletScreen(this.s, {super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month, 1);
  String? uid;
  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final people = s.me!.isAdmin ? s.users.where((u) => !u.isAdmin).toList() : [s.me!];
    final user = people.where((u) => u.id == uid).firstOrNull ?? (people.isEmpty ? null : people.first);
    final last = DateTime(month.year, month.month + 1, 0).day;
    var weekdays = 0, elapsedWeekdays = 0;
    for (var d = 1; d <= last; d++) {
      final dt = DateTime(month.year, month.month, d);
      if (dt.weekday <= 5) {
        weekdays++;
        if (!dt.isAfter(DateTime.now())) elapsedWeekdays++;
      }
    }
    final recs = user == null ? <Attendance>[] : s.attendance.where((a) => a.userId == user.id && a.date.startsWith(DateFormat('yyyy-MM').format(month))).toList();
    final presentDays = recs.length;
    final absent = (elapsedWeekdays - presentDays).clamp(0, 99);
    final perDay = user == null || weekdays == 0 ? 0.0 : user.salary / weekdays;
    final net = perDay * presentDays;
    final worked = recs.fold(Duration.zero, (a, r) => a + r.workedTime);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, 'My Wallet'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        if (s.me!.isAdmin && people.isNotEmpty)
          DropdownButtonFormField<String>(
            initialValue: user?.id, decoration: const InputDecoration(labelText: 'Employee'),
            items: [for (final u in people) DropdownMenuItem(value: u.id, child: Text(u.name))], onChanged: (v) => setState(() => uid = v),
          ),
        const SizedBox(height: 10),
        Row(children: [
          IconButton.filledTonal(onPressed: () => setState(() => month = DateTime(month.year, month.month - 1, 1)), icon: const Icon(Icons.chevron_left)),
          Expanded(child: Center(child: Text(DateFormat('MMMM yyyy').format(month), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)))),
          IconButton.filledTonal(onPressed: () => setState(() => month = DateTime(month.year, month.month + 1, 1)), icon: const Icon(Icons.chevron_right)),
        ]),
        const SizedBox(height: 8),
        HeroCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Estimated net salary', style: TextStyle(color: Colors.white.withValues(alpha: .7), fontSize: 12)),
          Text(rs(net), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
          Text('of ${rs(user?.salary ?? 0)} monthly', style: TextStyle(color: Colors.white.withValues(alpha: .6), fontSize: 12)),
        ])),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 4, crossAxisSpacing: 10, childAspectRatio: 1.7,
          children: [
            Kpi('DAYS PRESENT', presentDays, Icons.check_circle_outline, color: Colors.green),
            Kpi('DAYS ABSENT', absent, Icons.person_off_outlined, color: Colors.red),
            Kpi('HOURS WORKED', worked.inHours, Icons.schedule, color: Colors.blue),
            Kpi('PER DAY (RS)', perDay.round(), Icons.today_outlined),
          ],
        ),
        const Padding(padding: EdgeInsets.all(8), child: Text('Estimate: monthly salary ÷ weekdays × days present. Replace with the backend payroll rules once the API is connected.', style: TextStyle(color: Colors.black45, fontSize: 12))),
      ]),
    );
  }
}

// ───────────── Recycle bin ─────────────
class RecycleBinScreen extends StatelessWidget {
  final CrmStore crm;
  const RecycleBinScreen(this.crm, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: topBar(context, 'Recycle Bin'),
        body: crm.bin.isEmpty
            ? const EmptyState(Icons.delete_outline, 'The bin is empty.\nDeleted items can be put back from here.')
            : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
                for (final e in crm.bin.toList())
                  Card(
                    child: ListTile(
                      title: Text('${e['rec']['name'] ?? e['rec']['title'] ?? e['rec']['subject'] ?? 'Item'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${e['module']} · deleted ${DateFormat('d MMM, h:mm a').format(DateTime.parse(e['deletedAt']))}'),
                      trailing: FilledButton.tonal(onPressed: () => crm.restore(e), child: const Text('Put back')),
                    ),
                  ),
              ]),
      );
}

// ───────────── Audit logs ─────────────
class LogsScreen extends StatelessWidget {
  final CrmStore crm;
  const LogsScreen(this.crm, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: topBar(context, 'System Logs'),
        body: crm.logs.isEmpty
            ? const EmptyState(Icons.history, 'No activity yet.')
            : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
                for (final l in crm.logs)
                  Card(child: ListTile(
                    dense: true,
                    leading: StatusChip('${l['action']}'),
                    title: Text('${l['desc']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${l['user']} · ${DateFormat('d MMM, h:mm a').format(DateTime.parse(l['at']))}'),
                  )),
              ]),
      );
}

// ───────────── Settings ─────────────
class SettingsScreen extends StatefulWidget {
  final AppStore s;
  final CrmStore crm;
  const SettingsScreen(this.s, this.crm, {super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final target = TextEditingController(text: widget.crm.monthlyTarget.toStringAsFixed(0));
  final cur = TextEditingController(), nw = TextEditingController(), cf = TextEditingController();
  String? msg;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: topBar(context, 'System Settings'),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          const SectionTitle('Company monthly target'),
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
            TextField(controller: target, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Target (\$)')),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: () {
              widget.crm.setTarget(double.tryParse(target.text) ?? widget.crm.monthlyTarget);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Target updated')));
            }, child: const Text('Update goal'))),
          ]))),
          const SectionTitle('Change password'),
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
            TextField(controller: cur, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
            const SizedBox(height: 10),
            TextField(controller: nw, obscureText: true, decoration: const InputDecoration(labelText: 'New password')),
            const SizedBox(height: 10),
            TextField(controller: cf, obscureText: true, decoration: const InputDecoration(labelText: 'Confirm new password')),
            if (msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(msg!, style: TextStyle(color: msg == 'Password changed' ? Colors.green : Colors.red))),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: () {
              final me = widget.s.me!;
              setState(() {
                if (cur.text != me.password) {
                  msg = 'Current password is wrong';
                } else if (nw.text.length < 6) {
                  msg = 'Use at least 6 characters';
                } else if (nw.text != cf.text) {
                  msg = 'Passwords do not match';
                } else {
                  me.password = nw.text;
                  widget.s.touch();
                  msg = 'Password changed';
                  cur.clear(); nw.clear(); cf.clear();
                }
              });
            }, child: const Text('Change password'))),
          ]))),
        ]),
      );
}

/// The wallet is in rupees, like the CRM's wallet page.
String rs(num v) => 'Rs ${NumberFormat.decimalPattern().format(v.round())}';
