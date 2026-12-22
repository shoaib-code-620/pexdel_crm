import 'api/api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'access.dart';
import 'profile.dart';
import 'crm_store.dart';
import 'hr.dart';
import 'models.dart';
import 'payroll.dart';
import 'screens.dart';
import 'store.dart';
import 'theme.dart';

// ───────────── Attendance (staff report + salary) ─────────────
class StaffAttendanceScreen extends StatefulWidget {
  final AppStore s;
  final CrmStore crm;
  const StaffAttendanceScreen(this.s, this.crm, {super.key});
  @override
  State<StaffAttendanceScreen> createState() => _StaffAttendanceState();
}

class _StaffAttendanceState extends State<StaffAttendanceScreen> {
  DateTimeRange? range;
  String? userId;
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month, 1);

  @override
  Widget build(BuildContext context) {
    final s = widget.s, crm = widget.crm;
    final emps = s.users.where((u) => !u.isOwner).toList();
    bool inRange(Attendance a) {
      if (range == null) return a.date == dayKey(DateTime.now());
      final d = DateTime.parse(a.date);
      return !d.isBefore(DateTime(range!.start.year, range!.start.month, range!.start.day)) && !d.isAfter(range!.end);
    }

    final list = s.attendance.where((a) => inRange(a) && (userId == null || a.userId == userId)).toList()..sort((a, b) => b.clockIn.compareTo(a.clockIn));
    final working = list.where((a) => a.clockOut == null && !a.onBreak).length;
    final onBreak = list.where((a) => a.onBreak).length;
    final out = list.where((a) => a.clockOut != null).length;
    final stats = {for (final u in emps) u: Payroll.month(s, crm, u, month)};
    final totalSalary = stats.values.fold<double>(0, (a, st) => a + st.salary);
    final payable = stats.values.fold<double>(0, (a, st) => a + st.net);

    Widget tile(String l, num v, Color c, {Color fg = ink}) => Tile(
          color: c, padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(l.toUpperCase(), maxLines: 1, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .6, color: fg.withValues(alpha: .7)))),
            const SizedBox(height: 12),
            CountText(v, size: 24, color: fg),
          ]),
        );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, 'Attendance', actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.file_download_outlined),
          tooltip: 'Export',
          onSelected: (v) => v == 'att'
              ? copyCsv(context, 'Attendance', attendanceRows(s, list))
              : copyCsv(context, 'Salary sheet', [
                  ['Employee', 'Salary', 'Present', 'Late', 'Half days', 'Absent', 'Leave', 'Deduction days', 'Net pay'],
                  for (final e in stats.entries) [e.key.name, e.value.salary.round(), e.value.present, e.value.late, e.value.halfDays, e.value.absent, e.value.leaveDays, e.value.deductionDays, e.value.net.round()],
                ]),
          itemBuilder: (_) => [const PopupMenuItem(value: 'att', child: Text('Copy attendance (CSV)')), const PopupMenuItem(value: 'pay', child: Text('Copy salary sheet (CSV)'))],
        ),
      ]),
      body: RefreshIndicator(color: brand, onRefresh: () => s.refresh(quiet: false), child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 140), children: [
        const Text('Clock-in/out times, break durations and total net working hours.', style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50), foregroundColor: ink, side: const BorderSide(color: ink, width: 1.3), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            icon: const Icon(Icons.date_range, size: 18),
            label: Text(range == null ? 'Today' : '${DateFormat('d MMM').format(range!.start)} – ${DateFormat('d MMM').format(range!.end)}', overflow: TextOverflow.ellipsis),
            onPressed: () async {
              final r = await showDateRangePicker(context: context, firstDate: DateTime(2024), lastDate: DateTime.now());
              if (r != null) setState(() => range = r);
            },
          )),
          const SizedBox(width: 10),
          Expanded(child: DropdownButtonFormField<String?>(
            initialValue: userId, isExpanded: true,
            items: [const DropdownMenuItem(value: null, child: Text('All employees')), for (final u in emps) DropdownMenuItem(value: u.id, child: Text(u.name, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => userId = v),
          )),
        ]),
        if (range != null) Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => setState(() => range = null), child: const Text('Clear dates', style: TextStyle(color: ink, fontWeight: FontWeight.w700)))),
        const SizedBox(height: 10),
        Row(children: [for (final w in [tile('Logs', list.length, card), tile('Working', working, sage), tile('Break', onBreak, butter), tile('Out', out, ink, fg: paper)]) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: w))]),
        const SizedBox(height: 6),
        if (list.isEmpty) const EmptyState(Icons.event_busy_outlined, 'No attendance records for this selection.'),
        for (final a in list) AttendanceTile(a, name: a.userName.isNotEmpty ? a.userName : (s.users.where((u) => u.id == a.userId).firstOrNull?.name ?? '?')),
        // ── salary
        SectionTitle('Salary for ${DateFormat('MMMM yyyy').format(month)}'),
        Row(children: [
          IconButton.filledTonal(onPressed: () => setState(() => month = DateTime(month.year, month.month - 1, 1)), icon: const Icon(Icons.chevron_left)),
          const Spacer(),
          TextButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(backgroundColor: paper, body: SafeArea(child: HrSettingsScreen(s, crm))))),
            icon: const Icon(Icons.tune, size: 18, color: ink), label: const Text('Salary rules', style: TextStyle(color: ink, fontWeight: FontWeight.w700)),
          ),
          const Spacer(),
          IconButton.filledTonal(onPressed: () => setState(() => month = DateTime(month.year, month.month + 1, 1)), icon: const Icon(Icons.chevron_right)),
        ]),
        const Text('Days worked, days off and lateness taken from the attendance, and the pay that adds up to.', style: TextStyle(color: Colors.black54, fontSize: 12.5)),
        const SizedBox(height: 10),
        Row(children: [for (final w in [tile('Employees', emps.length, card), tile('Total salary', totalSalary, butter), tile('Payable', payable, sage)]) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: w))]),
        const SizedBox(height: 8),
        for (final e in stats.entries)
          Column(children: [
            InkWell(
              onTap: () async {
                final c = TextEditingController(text: e.key.salary.toStringAsFixed(0));
                final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
                  title: Text('${e.key.name}: monthly salary'),
                  content: TextField(controller: c, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Rs per month')),
                  actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save'))],
                ));
                if (ok == true) {
                  e.key.salary = double.tryParse(c.text) ?? e.key.salary;
                  s.touch();
                  crm.log(s.me!.name, 'Updated', 'Salary for ${e.key.name}');
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.key.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    Text('Salary Rs ${NumberFormat.decimalPattern().format(e.value.salary)}  ·  Present ${e.value.present}  ·  Absent ${e.value.absent}  ·  Late ${e.value.late}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
                  ])),
                  Text('Rs ${NumberFormat.decimalPattern().format(e.value.net.round())}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                ]),
              ),
            ),
            const Divider(),
          ]),
      ])),
    );
  }
}

// ───────────── User management ─────────────
class UsersScreen extends StatefulWidget {
  final AppStore s;
  final CrmStore crm;
  const UsersScreen(this.s, this.crm, {super.key});
  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  AppStore get s => widget.s;
  CrmStore get crm => widget.crm;
  final _shown = <String>{}; // users whose password is revealed right now
  bool get _allShown => s.users.isNotEmpty && s.users.every((u) => _shown.contains(u.id));
  Map<String, String?>? _server; // passwords fetched from the server, never saved on the phone

  String _pw(AppUser u) => s.remote ? (_server?[u.id] ?? '') : u.password;

  /// Fetches the passwords once. False when the server cannot give them yet.
  Future<bool> _loadPasswords() async {
    if (!s.remote || _server != null) return true;
    try {
      final got = await s.api!.passwords();
      if (mounted) setState(() => _server = got);
      return true;
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.status == 404 ? 'Showing passwords is not switched on on the server yet.' : e.message)));
      }
      return false;
    }
  }

  void _open(BuildContext c, AppUser? u) => Navigator.push(c, MaterialPageRoute(builder: (_) => UserEditor(s, crm, u)));

  /// Only a Super Admin may look at stored passwords.
  bool get _canSee => s.me!.isOwner;

  Widget _passwordLine(AppUser u) {
    final pw = _pw(u);
    final has = pw.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: InkWell(
        onTap: has ? () { Clipboard.setData(ClipboardData(text: pw)); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password copied'))); } : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: butter.withValues(alpha: .55), borderRadius: BorderRadius.circular(10)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.key_rounded, size: 15),
            const SizedBox(width: 6),
            Flexible(child: Text(has ? pw : 'Not available: the server keeps passwords scrambled', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, fontFamily: has ? 'monospace' : null))),
            if (has) ...[const SizedBox(width: 8), const Icon(Icons.copy_rounded, size: 14, color: Colors.black45)],
          ]),
        ),
      ),
    );
  }

  Widget _row(AppUser u, {Key? key}) => Container(
        key: key,
        margin: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: hair)),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => s.remote
              ? ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('View only for now: change users on the website.')))
              : _open(context, u),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: u.active ? brand : Colors.black12, borderRadius: BorderRadius.circular(14), border: Border.all(color: ink, width: 1.2)), child: Text(u.name.isEmpty ? '?' : u.name[0].toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18))),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                Text(u.username.isEmpty ? u.email : '${u.email}  ·  @${u.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black54, fontSize: 12.5)),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  StatusChip(roleLabels[u.role] ?? u.role),
                  if (u.department.isNotEmpty) Text(u.department, style: const TextStyle(fontSize: 12, color: Colors.black54, fontWeight: FontWeight.w600)),
                ]),
                if (_canSee && _shown.contains(u.id)) _passwordLine(u),
              ])),
              ...[
                if (_canSee)
                  IconButton(
                    tooltip: _shown.contains(u.id) ? 'Hide password' : 'Show password',
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      HapticFeedback.selectionClick();
                      if (!_shown.contains(u.id) && !await _loadPasswords()) return;
                      if (mounted) setState(() => _shown.contains(u.id) ? _shown.remove(u.id) : _shown.add(u.id));
                    },
                    icon: Icon(_shown.contains(u.id) ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  ),
                Switch(value: u.active, onChanged: s.remote || u.id == s.me!.id ? null : (v) { u.active = v; s.touch(); crm.log(s.me!.name, v ? 'Enabled User' : 'Disabled User', u.name); }),
              ],
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final users = crm.inManualOrder('users', [for (final u in s.users) {'id': u.id}]).map((r) => s.users.firstWhere((u) => u.id == r['id'])).toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, 'User Management'),
      floatingActionButton: s.remote ? null : FloatingActionButton.extended(onPressed: () => _open(context, null), icon: const Icon(Icons.add), label: const Text('Add user')),
      body: ReorderableListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 140),
        buildDefaultDragHandles: false,
        header: Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Expanded(child: Text('${s.users.length} registered users · hold a person and drag to reorder', style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600))),
            if (_canSee)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: ink, side: const BorderSide(color: ink, width: 1.3), visualDensity: VisualDensity.compact),
                onPressed: () async {
                  HapticFeedback.selectionClick();
                  if (!_allShown && !await _loadPasswords()) return;
                  if (mounted) setState(() { if (_allShown) { _shown.clear(); } else { _shown.addAll(s.users.map((u) => u.id)); } });
                },
                icon: Icon(_allShown ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 17),
                label: Text(_allShown ? 'Hide passwords' : 'Show passwords', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
          ]),
        ),
        onReorderStart: (_) => HapticFeedback.mediumImpact(),
        proxyDecorator: (child, _, __) => Material(color: Colors.transparent, child: Transform.scale(scale: 1.02, child: child)),
        onReorderItem: (o, n) {
          HapticFeedback.selectionClick();
          final ids = [for (final u in users) u.id];
          ids.insert(n, ids.removeAt(o));
          crm.setManualOrder('users', ids);
        },
        children: [for (var i = 0; i < users.length; i++) ReorderableDelayedDragStartListener(key: ValueKey(users[i].id), index: i, child: _row(users[i]))],
      ),
    );
  }
}

class UserEditor extends StatefulWidget {
  final AppStore s;
  final CrmStore crm;
  final AppUser? user;
  const UserEditor(this.s, this.crm, this.user, {super.key});
  @override
  State<UserEditor> createState() => _UserEditorState();
}

class _UserEditorState extends State<UserEditor> {
  late final name = TextEditingController(text: widget.user?.name), username = TextEditingController(text: widget.user?.username);
  late final email = TextEditingController(text: widget.user?.email), pw = TextEditingController(text: widget.user?.password);
  late final sal = TextEditingController(text: widget.user == null ? '' : widget.user!.salary.toStringAsFixed(0));
  late final msg = TextEditingController(text: widget.user?.disableMessage);
  bool showPw = false;
  late String role = widget.user?.role ?? 'agent';
  late bool active = widget.user?.active ?? true;
  late String performer = widget.user?.performer ?? '';
  late Set<String> perms = {...(widget.user?.perms ?? defaultPerms('agent'))};

  void _save() {
    if (name.text.trim().isEmpty || email.text.trim().isEmpty || pw.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Name, email and password are required')));
      return;
    }
    final s = widget.s;
    final u = widget.user ?? s.newUser(name.text.trim(), email.text.trim(), pw.text, role, 0);
    u..name = name.text.trim()..username = username.text.trim()..email = email.text.trim()..password = pw.text..role = role
      ..active = active..disableMessage = msg.text.trim()..performer = performer..salary = double.tryParse(sal.text) ?? 0..perms = perms.toList();
    widget.user == null ? s.saveUser(u) : s.touch();
    widget.crm.log(s.me!.name, widget.user == null ? 'Created User' : 'Updated User', '${u.name} (${roleLabels[role]})');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final team = widget.crm.list('team').map((m) => '${m['name']}').toList();
    final groups = <String, List<Perm>>{};
    for (final p in allPerms) { (groups[p.group] ??= []).add(p); }
    return Scaffold(
      backgroundColor: paper,
      appBar: topBar(context, widget.user == null ? 'Add new user' : 'Edit user'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 40), children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name')), const SizedBox(height: 10),
        TextField(controller: username, decoration: const InputDecoration(labelText: 'Username')), const SizedBox(height: 10),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email address')), const SizedBox(height: 10),
        TextField(
          controller: pw, obscureText: !showPw,
          decoration: InputDecoration(
            labelText: widget.user == null ? 'Password' : 'Password (change to reset)',
            suffixIcon: IconButton(tooltip: showPw ? 'Hide password' : 'Show password', icon: Icon(showPw ? Icons.visibility_off_outlined : Icons.visibility_outlined), onPressed: () => setState(() => showPw = !showPw)),
          ),
        ), const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: role, isExpanded: true, decoration: const InputDecoration(labelText: 'Assign role'),
          items: [for (final e in roleLabels.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => setState(() { role = v!; perms = {...defaultPerms(role)}; }),
        ),
        const SizedBox(height: 10),
        TextField(controller: sal, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Monthly salary (Rs)')), const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: team.contains(performer) ? performer : null, isExpanded: true, decoration: const InputDecoration(labelText: 'Linked sales performer'),
          items: [for (final t in team) DropdownMenuItem(value: t, child: Text(t))], onChanged: (v) => performer = v ?? '',
        ),
        const SizedBox(height: 10),
        const InputDecorator(decoration: InputDecoration(labelText: 'Company'), child: Text('Systematic IT Solutions')),
        const SizedBox(height: 6),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Account active', style: TextStyle(fontWeight: FontWeight.w700)), value: active, onChanged: (v) => setState(() => active = v)),
        if (!active) TextField(controller: msg, maxLines: 2, decoration: const InputDecoration(labelText: 'Message shown when they try to sign in')),
        const SectionTitle('What can this person open?'),
        const Text('Off hides the menu item and refuses the address. Overview and My Profile always stay available.', style: TextStyle(color: Colors.black54, fontSize: 12.5)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => setState(() => perms = allPerms.map((p) => p.key).toSet()), child: const Text('All on'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: () => setState(() => perms = {'overview'}), child: const Text('All off'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: () => setState(() => perms = {...defaultPerms(role)}), child: const Text('Reset to role'))),
        ]),
        for (final g in groups.entries) ...[
          Padding(padding: const EdgeInsets.fromLTRB(2, 18, 2, 4), child: Text(g.key.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.6, color: Colors.black45))),
          for (final p in g.value)
            SwitchListTile(
              contentPadding: EdgeInsets.zero, dense: true,
              title: Text(p.label, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(p.hint, style: const TextStyle(fontSize: 12)),
              value: perms.contains(p.key), activeThumbColor: brand,
              onChanged: (v) => setState(() => v ? perms.add(p.key) : perms.remove(p.key)),
            ),
        ],
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: _save, child: Text(widget.user == null ? 'Create user' : 'Save changes'))),
        if (widget.user != null && widget.user!.id != widget.s.me!.id)
          TextButton(
            onPressed: () async {
              final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
                title: Text('Delete ${widget.user!.name}?'), content: const Text('They are set aside in the Recycle Bin and can be put back.'),
                actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete'))],
              ));
              if (ok == true) {
                widget.crm.bin.insert(0, {'module': 'users', 'deletedAt': DateTime.now().toIso8601String(), 'rec': widget.user!.toJson()});
                widget.s.deleteUser(widget.user!);
                widget.crm.log(widget.s.me!.name, 'Deleted User', widget.user!.name);
                widget.crm.touch();
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: const Text('Delete user', style: TextStyle(color: Color(0xFFB83A2E), fontWeight: FontWeight.w700)),
          ),
      ]),
    );
  }
}
