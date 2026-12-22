// HR Settings and System Settings as the website holds them. Saving always sends the whole form back.
import 'package:flutter/material.dart';
import 'api/api_client.dart';
import 'crm_store.dart';
import 'hr.dart' show openModule;
import 'modules.dart';
import 'store.dart';
import 'theme.dart';

const _dayNames = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
const ruleNumbers = {
  'early_checkin_minutes': 'Early check-in allowed (min)',
  'early_off_minutes': 'Early off counts after (min)',
  'half_day_minutes': 'Half day below (min worked)',
  'lates_per_off': 'Lates per day off',
  'free_signups_per_day': 'Viewrec signups per day (goal)',
};
const ruleSwitches = {
  'half_day_enabled': 'Half days are counted',
  'early_off_counts_toward_lates': 'Early off counts as a late',
  'auto_absent_enabled': 'Mark absent automatically',
  'sick_leave_requires_attachment': 'Sick leave needs an attachment',
};

/// Weekly offs arrive as text. Returns null when it cannot be read, so it is never overwritten.
List<int>? weeklyOffs(dynamic v) {
  final text = '${v ?? ''}'.trim();
  if (v is List) return [for (final e in v) int.parse('$e')];
  if (text.isEmpty || text == '[]') return [];
  if (!RegExp(r'^[\[\]"\s,0-6]+$').hasMatch(text)) return null;
  return [for (final m in RegExp(r'[0-6]').allMatches(text)) int.parse(m.group(0)!)];
}

/// The website's rules form: every field, with the changed values laid over what the server holds.
Map<String, dynamic> rulesBody(Map<String, dynamic> server, List<int> offs) => {
      'weekly_offs': offs,
      for (final k in ruleNumbers.keys) k: num.tryParse('${server[k]}')?.toInt() ?? server[k],
      'late_deduction_order': server['late_deduction_order'],
      'leave_approval_flow': server['leave_approval_flow'],
      for (final k in ruleSwitches.keys) k: server[k] == true,
      'require_biometric_clock': server['require_biometric_clock'] == true,
    };

/// The scoreboard figures form: everything sent back as it is, only the target changed.
Map<String, dynamic> statsBody(Map<String, dynamic> row, num target) => {
      for (final e in row.entries)
        if (e.value != null && !const {'id', 'company_id', 'created_at', 'updated_at'}.contains(e.key)) e.key: e.value,
      'monthly_target': target,
    };

void _say(BuildContext c, String text) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

Future<bool> _sure(BuildContext context, String title, String body) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(title: Text(title), content: Text(body), actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
      ]),
    ) ==
    true;

class ServerHrSettings extends StatefulWidget {
  final AppStore s;
  final CrmStore crm;
  const ServerHrSettings(this.s, this.crm, {super.key});
  @override
  State<ServerHrSettings> createState() => _ServerHrSettingsState();
}

class _ServerHrSettingsState extends State<ServerHrSettings> {
  Map<String, dynamic>? rules;
  List<Map> incentives = const [], roster = const [];
  List<int>? offs;
  String? error;
  bool busy = false;
  final ctrls = {for (final k in ruleNumbers.keys) k: TextEditingController()};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.s.client!.get('/web/admin/hr/settings');
      final d = r is Map && r['data'] is Map ? r['data'] as Map : const {};
      final found = d['rules'] is Map ? Map<String, dynamic>.from(d['rules'] as Map) : null;
      if (!mounted) return;
      setState(() {
        rules = found;
        offs = weeklyOffs(found?['weekly_offs']);
        incentives = [for (final e in (d['incentives'] is List ? d['incentives'] as List : const [])) if (e is Map) e];
        roster = [for (final e in (d['roster'] is List ? d['roster'] as List : const [])) if (e is Map) e];
        for (final k in ruleNumbers.keys) {
          ctrls[k]!.text = '${found?[k] ?? ''}';
        }
        error = found == null ? 'The rules could not be read. Please use the website.' : null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  Future<void> _save() async {
    final r = rules!;
    for (final k in ruleNumbers.keys) {
      final n = int.tryParse(ctrls[k]!.text.trim());
      if (n == null) return _say(context, '${ruleNumbers[k]}: enter a whole number');
      r[k] = n;
    }
    if (!await _sure(context, 'Save attendance rules?', 'This changes the rules on the website for the whole company.') || !mounted) return;
    setState(() => busy = true);
    try {
      final res = await widget.s.client!.post('/web/admin/hr/settings/rules', rulesBody(r, offs!));
      if (mounted) _say(context, res is Map && '${res['message'] ?? ''}'.isNotEmpty ? '${res['message']}' : 'Rules saved on the website');
    } on ApiException catch (e) {
      if (mounted) _say(context, e.message);
    }
    await _load();
    if (mounted) setState(() => busy = false);
  }

  Widget _pick(String key, String label, Map<String, String> options) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: DropdownButtonFormField<String>(
          key: ValueKey('$key${rules![key]}'),
          initialValue: options.containsKey(rules![key]) ? '${rules![key]}' : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [for (final o in options.entries) DropdownMenuItem(value: o.key, child: Text(o.value))],
          onChanged: (v) => rules![key] = v,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final r = rules;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, 'HR Settings'),
      body: RefreshIndicator(
        color: brand,
        onRefresh: _load,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 140), children: [
          if (error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(error!, style: const TextStyle(fontWeight: FontWeight.w700)))
          else if (r == null) const LinearProgressIndicator(color: brand),
          if (r != null) ...[
            const SectionTitle('The working week'),
            if (offs == null)
              const Text('Weekly offs: change them on the website.')
            else ...[
              Wrap(spacing: 8, children: [
                for (var i = 0; i < 7; i++)
                  FilterChip(label: Text(_dayNames[i]), labelStyle: TextStyle(color: offs!.contains(i) ? Colors.white : ink, fontWeight: FontWeight.w700), checkmarkColor: Colors.white, selected: offs!.contains(i), onSelected: (v) => setState(() => v ? offs!.add(i) : offs!.remove(i))),
              ]),
              const Padding(padding: EdgeInsets.only(top: 6), child: Text('Selected days are weekly offs.', style: TextStyle(color: Colors.black45, fontSize: 12))),
            ],
            const SectionTitle('Attendance rules'),
            for (final e in ruleNumbers.entries) ...[const SizedBox(height: 10), TextField(controller: ctrls[e.key], keyboardType: TextInputType.number, decoration: InputDecoration(labelText: e.value))],
            _pick('leave_approval_flow', 'Leave approval', const {'tl_then_hr': 'Team Lead first, then HR', 'hr_only': 'HR only'}),
            _pick('late_deduction_order', 'Late deduction comes from', const {'casual_then_unpaid': 'Casual leave first, then unpaid', 'unpaid': 'Unpaid'}),
            for (final e in ruleSwitches.entries)
              SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(e.value), value: r[e.key] == true, onChanged: (v) => setState(() => r[e.key] = v)),
            const SizedBox(height: 8),
            if (offs != null) FilledButton(onPressed: busy ? null : _save, child: Text(busy ? 'Saving…' : 'Save rules')),
          ],
          const SectionTitle('Lists'),
          for (final item in [
            (Modules.shifts, 'Shifts', 'Working hours'), (Modules.holidays, 'Holidays', 'Days nobody is marked absent'),
            (Modules.departments, 'Departments', 'Sales, Support, HR…'), (Modules.leaveTypes, 'Leave types', 'Quotas and paid or unpaid'),
          ])
            Card(child: ListTile(
              leading: Icon(item.$1.icon), title: Text(item.$2, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(item.$3), trailing: const Icon(Icons.chevron_right),
              onTap: () => openModule(context, widget.s, widget.crm, item.$1),
            )),
          if (roster.isNotEmpty) const SectionTitle('Who works which shift'),
          for (final e in roster)
            ListTile(dense: true, contentPadding: EdgeInsets.zero,
                title: Text('${(e['user'] is Map ? e['user']['name'] : null) ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: Text('${(e['shift'] is Map ? e['shift']['name'] : null) ?? 'No shift'}')),
          if (incentives.isNotEmpty) const SectionTitle('Targets and bonuses'),
          for (final e in incentives)
            ListTile(dense: true, contentPadding: EdgeInsets.zero,
                title: Text('${e['label'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: '${e['note'] ?? ''}'.isEmpty ? null : Text('${e['note']}'),
                trailing: e['reward_amount'] == null ? null : Text('${e['reward_currency'] ?? ''} ${e['reward_amount']}')),
        ]),
      ),
    );
  }
}

class ServerSystemSettings extends StatefulWidget {
  final AppStore s;
  final CrmStore crm;
  const ServerSystemSettings(this.s, this.crm, {super.key});
  @override
  State<ServerSystemSettings> createState() => _ServerSystemSettingsState();
}

class _ServerSystemSettingsState extends State<ServerSystemSettings> {
  final target = TextEditingController(), cur = TextEditingController(), nw = TextEditingController(), cf = TextEditingController();
  Map<String, dynamic>? stats;
  String? targetNote, msg;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.s.client!.get('/web/admin/settings');
      final d = r is Map && r['data'] is Map ? (r['data'] as Map)['stats_row'] : null;
      if (!mounted) return;
      setState(() {
        stats = d is Map ? Map<String, dynamic>.from(d) : null;
        target.text = stats == null ? '' : '${num.tryParse('${stats!['monthly_target']}')?.round() ?? ''}';
        targetNote = stats == null ? 'The target could not be read.' : null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => targetNote = e.message);
    }
  }

  Future<void> _saveTarget() async {
    final t = num.tryParse(target.text.trim());
    if (t == null || t < 0) return _say(context, 'Enter the target as a number');
    if (!await _sure(context, 'Change the monthly target?', 'The new target shows on the website for everyone.') || !mounted) return;
    setState(() => busy = true);
    try {
      await _load(); // send back the newest figures, not the ones from when the screen opened
      if (stats == null) return;
      await widget.s.client!.post('/web/admin/stats/update', statsBody(stats!, t));
      await widget.crm.pullDashboard();
      if (mounted) _say(context, 'Target saved on the website');
    } on ApiException catch (e) {
      if (mounted) _say(context, e.message);
    } finally {
      await _load();
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _password() async {
    if (nw.text.length < 8) return setState(() => msg = 'Use at least 8 characters');
    if (nw.text != cf.text) return setState(() => msg = 'Passwords do not match');
    final r = await widget.s.changePassword(cur.text, nw.text);
    if (!mounted) return;
    setState(() {
      msg = r ?? 'Password changed';
      if (r == null) {
        cur.clear();
        nw.clear();
        cf.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: topBar(context, 'System Settings'),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 140), children: [
          const SectionTitle('Company monthly target'),
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
            if (targetNote != null)
              Text(targetNote!)
            else ...[
              TextField(controller: target, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Target (\$)')),
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: FilledButton(onPressed: busy || stats == null ? null : _saveTarget, child: const Text('Update goal'))),
            ],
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
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _password, child: const Text('Change password'))),
          ]))),
        ]),
      );
}
