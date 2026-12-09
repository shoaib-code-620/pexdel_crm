import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'models.dart';
import 'store.dart';
import 'theme.dart';

// ───────────── Login ─────────────
Widget sectionCard({required Widget child, EdgeInsets? padding}) =>
    Card(child: Padding(padding: padding ?? const EdgeInsets.all(16), child: child));

class Stat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const Stat(this.label, this.value, this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            CircleAvatar(backgroundColor: Theme.of(context).colorScheme.primaryContainer, child: Icon(icon, color: Theme.of(context).colorScheme.primary)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600)),
              Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            ])),
          ]),
        ),
      );
}

AppBar bar(AppStore s, String title, {List<Widget> extra = const []}) => topBar(null, title, actions: [
      ...extra,
      if (shellKey.currentState == null)
        IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout_rounded), onPressed: s.logout),
    ]);

class NotifBell extends StatelessWidget {
  final AppStore s;
  const NotifBell(this.s, {super.key});
  @override
  Widget build(BuildContext context) => Icon(Icons.notifications_outlined);
}

// ───────────── Admin ─────────────
class AttendanceTile extends StatelessWidget {
  final Attendance a;
  final String name;
  const AttendanceTile(this.a, {required this.name, super.key});
  @override
  Widget build(BuildContext context) {
    final t = DateFormat('h:mm a');
    final status = a.clockOut != null ? 'Finished' : a.onBreak ? 'On break' : 'Working';
    return FadeIn(child: Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: hair)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 52,
            child: Column(children: [
              Text(DateFormat('dd').format(a.clockIn), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -.8, height: 1)),
              const SizedBox(height: 2),
              Text(DateFormat('MMM').format(a.clockIn).toUpperCase(), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: Colors.black54)),
            ]),
          ),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: -.2)),
            const SizedBox(height: 3),
            Text('${t.format(a.clockIn)}  →  ${a.clockOut != null ? t.format(a.clockOut!) : 'now'}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text('Worked ${fmtDur(a.workedTime)}  ·  ${a.breaks.length} ${a.breaks.length == 1 ? 'break' : 'breaks'} (${fmtDur(a.breakTime)})', style: const TextStyle(color: Colors.black54, fontSize: 12.5)),
          ])),
          StatusChip(status),
        ]),
      ),
    ));
  }
}

class AdminAttendance extends StatefulWidget {
  final AppStore s;
  const AdminAttendance(this.s, {super.key});
  @override
  State<AdminAttendance> createState() => _AdminAttendanceState();
}

class _AdminAttendanceState extends State<AdminAttendance> {
  DateTime day = DateTime.now();
  String? userId;
  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final list = s.attendance.where((a) => a.date == dayKey(day) && (userId == null || a.userId == userId)).toList();
    final emps = s.users.where((u) => !u.isAdmin).toList();
    final absent = emps.where((u) => u.active && !s.attendance.any((a) => a.userId == u.id && a.date == dayKey(day))).toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: bar(s, 'Attendance'),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(DateFormat('EEE, d MMM yyyy').format(day)),
              onPressed: () async {
                final d = await showDatePicker(context: context, initialDate: day, firstDate: DateTime(2024), lastDate: DateTime.now());
                if (d != null) setState(() => day = d);
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<String?>(
              initialValue: userId, isExpanded: true,
              decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12), isDense: true),
              items: [const DropdownMenuItem(value: null, child: Text('All employees')), for (final u in emps) DropdownMenuItem(value: u.id, child: Text(u.name))],
              onChanged: (v) => setState(() => userId = v),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        if (list.isEmpty) sectionCard(child: const Text('No records for this day.', style: TextStyle(color: Colors.grey))),
        for (final a in list) AttendanceTile(a, name: s.users.where((u) => u.id == a.userId).firstOrNull?.name ?? '?'),
        if (userId == null && absent.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Absent (${absent.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
          for (final u in absent) Card(child: ListTile(leading: const Icon(Icons.person_off_outlined, color: Colors.red), title: Text(u.name), subtitle: Text(u.email))),
        ],
      ]),
    );
  }
}

class AdminUsers extends StatelessWidget {
  final AppStore s;
  const AdminUsers(this.s, {super.key});

  void edit(BuildContext context, AppUser? u) {
    final name = TextEditingController(text: u?.name), email = TextEditingController(text: u?.email);
    final pw = TextEditingController(text: u?.password), sal = TextEditingController(text: u == null ? '' : u.salary.toStringAsFixed(0));
    String role = u?.role ?? 'employee';
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(u == null ? 'Add User' : 'Edit User', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
              const SizedBox(height: 8),
              TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
              const SizedBox(height: 8),
              TextField(controller: pw, decoration: const InputDecoration(labelText: 'Password')),
              const SizedBox(height: 8),
              TextField(controller: sal, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Monthly salary')),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [ButtonSegment(value: 'employee', label: Text('Employee')), ButtonSegment(value: 'admin', label: Text('Admin'))],
                selected: {role}, onSelectionChanged: (v) => set(() => role = v.first),
              ),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: FilledButton(
                onPressed: () {
                  if (name.text.trim().isEmpty || email.text.trim().isEmpty || pw.text.isEmpty) return;
                  final salary = double.tryParse(sal.text) ?? 0;
                  if (u == null) {
                    s.saveUser(s.newUser(name.text.trim(), email.text.trim(), pw.text, role, salary));
                  } else {
                    u..name = name.text.trim()..email = email.text.trim()..password = pw.text..role = role..salary = salary;
                    s.touch();
                  }
                  Navigator.pop(ctx);
                },
                child: const Text('Save'),
              )),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: bar(s, 'User Management'),
        floatingActionButton: FloatingActionButton.extended(onPressed: () => edit(context, null), icon: const Icon(Icons.add), label: const Text('Add User')),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 90), children: [
          for (final u in s.users)
            Card(
              child: ListTile(
                leading: CircleAvatar(child: Text(u.name.isEmpty ? '?' : u.name[0].toUpperCase())),
                title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${u.email}\n${u.isAdmin ? 'Admin' : 'Employee'}${u.isAdmin ? '' : ' · ${NumberFormat.decimalPattern().format(u.salary)}/mo'}'),
                isThreeLine: true,
                onTap: () => edit(context, u),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Switch(value: u.active, onChanged: u.id == s.me!.id ? null : (v) { u.active = v; s.touch(); }),
                  if (u.id != s.me!.id)
                    IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
                      final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
                        title: Text('Delete ${u.name}?'), content: const Text('Their attendance records are deleted too.'),
                        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete'))]));
                      if (ok == true) s.deleteUser(u);
                    }),
                ]),
              ),
            ),
        ]),
      );
}

class AdminAnnouncements extends StatelessWidget {
  final AppStore s;
  const AdminAnnouncements(this.s, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: bar(s, 'Announcements'),
        floatingActionButton: FloatingActionButton.extended(
          icon: const Icon(Icons.add), label: const Text('Announce'),
          onPressed: () {
            final t = TextEditingController(), b = TextEditingController();
            showModalBottomSheet(context: context, isScrollControlled: true, builder: (ctx) => Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('New announcement', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                TextField(controller: t, decoration: const InputDecoration(labelText: 'Title')),
                const SizedBox(height: 8),
                TextField(controller: b, maxLines: 4, decoration: const InputDecoration(labelText: 'Message')),
                const SizedBox(height: 12),
                SizedBox(width: double.infinity, child: FilledButton(onPressed: () {
                  if (t.text.trim().isEmpty) return;
                  s.postAnnouncement(t.text.trim(), b.text.trim());
                  Navigator.pop(ctx);
                }, child: const Text('Post & notify everyone'))),
              ]),
            ));
          },
        ),
        body: AnnouncementList(s, canDelete: true),
      );
}

class AnnouncementList extends StatelessWidget {
  final AppStore s;
  final bool canDelete;
  const AnnouncementList(this.s, {this.canDelete = false, super.key});
  @override
  Widget build(BuildContext context) {
    if (s.announcements.isEmpty) return const EmptyState(Icons.campaign_outlined, 'Nothing announced yet.');
    const tones = [butter, sage, blush, sky];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 140), children: [
      for (var i = 0; i < s.announcements.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Tile(
            color: tones[i % tones.length],
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(s.announcements[i].title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5, letterSpacing: -.3, height: 1.2))),
                if (canDelete) GestureDetector(onTap: () => s.deleteAnnouncement(s.announcements[i]), child: const Icon(Icons.close_rounded, size: 22)),
              ]),
              if (s.announcements[i].body.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.announcements[i].body, style: const TextStyle(height: 1.35))),
              const SizedBox(height: 12),
              Text(DateFormat('d MMM yyyy  ·  h:mm a').format(s.announcements[i].createdAt).toUpperCase(), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: Colors.black54)),
            ]),
          ),
        ),
    ]);
  }
}

class AdminNotifications extends StatefulWidget {
  final AppStore s;
  const AdminNotifications(this.s, {super.key});
  @override
  State<AdminNotifications> createState() => _AdminNotificationsState();
}

class _AdminNotificationsState extends State<AdminNotifications> {
  final t = TextEditingController(), b = TextEditingController();
  String? to;
  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: bar(s, 'Notifications'),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        sectionCard(child: Column(children: [
          TextField(controller: t, decoration: const InputDecoration(labelText: 'Title')),
          const SizedBox(height: 8),
          TextField(controller: b, decoration: const InputDecoration(labelText: 'Message')),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            initialValue: to, decoration: const InputDecoration(labelText: 'Send to'),
            items: [const DropdownMenuItem(value: null, child: Text('Everyone')), for (final u in s.users.where((u) => !u.isAdmin)) DropdownMenuItem(value: u.id, child: Text(u.name))],
            onChanged: (v) => to = v,
          ),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            icon: const Icon(Icons.send), label: const Text('Send push notification'),
            onPressed: () {
              if (t.text.trim().isEmpty) return;
              s.sendNotification(t.text.trim(), b.text.trim(), toUserId: to);
              t.clear(); b.clear();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notification sent')));
            },
          )),
        ])),
        const SizedBox(height: 8),
        const Text('Sent', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final n in s.notifications)
          Card(child: ListTile(
            title: Text(n.title), subtitle: Text('${n.body}\n${n.toUserId == null ? 'Everyone' : s.users.where((u) => u.id == n.toUserId).firstOrNull?.name ?? '?'} · ${DateFormat('d MMM, h:mm a').format(n.createdAt)}'),
            isThreeLine: true,
          )),
      ]),
    );
  }
}

// ───────────── Employee ─────────────
