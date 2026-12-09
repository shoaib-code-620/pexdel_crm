import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'access.dart';
import 'crm_store.dart';
import 'models.dart';
import 'lock.dart';
import 'store.dart';
import 'theme.dart';

/// Quote a value for CSV.
String _q(Object? v) {
  final t = '${v ?? ''}';
  return t.contains(RegExp(r'[",\n]')) ? '"${t.replaceAll('"', '""')}"' : t;
}

String toCsv(List<List<Object?>> rows) => rows.map((r) => r.map(_q).join(',')).join('\n');

/// No file-sharing plugin yet: put the CSV on the clipboard so it can be pasted into WhatsApp, email or Sheets.
Future<void> copyCsv(BuildContext context, String what, List<List<Object?>> rows) async {
  await Clipboard.setData(ClipboardData(text: toCsv(rows)));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$what copied (${rows.length - 1} rows). Paste it into email, WhatsApp or a sheet.')));
  }
}

List<List<Object?>> attendanceRows(AppStore s, Iterable<Attendance> list) {
  final d = DateFormat('yyyy-MM-dd'), t = DateFormat('HH:mm');
  String hm(Duration x) => '${x.inHours}:${(x.inMinutes % 60).toString().padLeft(2, '0')}';
  return [
    ['Date', 'Employee', 'Clock in', 'Clock out', 'Break', 'Worked'],
    for (final a in list)
      [
        d.format(a.clockIn),
        s.users.where((u) => u.id == a.userId).map((u) => u.name).firstOrNull ?? a.userId,
        t.format(a.clockIn),
        a.clockOut == null ? '' : t.format(a.clockOut!),
        hm(a.breakTime),
        hm(a.workedTime),
      ],
  ];
}

class ProfileScreen extends StatelessWidget {
  final AppStore s;
  final CrmStore crm;
  const ProfileScreen(this.s, this.crm, {super.key});

  void _password(BuildContext context) {
    final cur = TextEditingController(), a = TextEditingController(), b = TextEditingController();
    String? err;
    bool busy = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Change password', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            TextField(controller: cur, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
            const SizedBox(height: 10),
            TextField(controller: a, obscureText: true, decoration: const InputDecoration(labelText: 'New password')),
            const SizedBox(height: 10),
            TextField(controller: b, obscureText: true, decoration: const InputDecoration(labelText: 'Repeat new password')),
            if (err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err!, style: const TextStyle(color: Color(0xFFB83A2E), fontWeight: FontWeight.w700))),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (a.text != b.text) return set(() => err = 'The new passwords do not match');
                        set(() { busy = true; err = null; });
                        final r = await s.changePassword(cur.text, a.text);
                        if (!ctx.mounted) return;
                        if (r == null) {
                          Navigator.pop(ctx);
                          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed')));
                        } else {
                          set(() { busy = false; err = r; });
                        }
                      },
                child: Text(busy ? 'Saving…' : 'Change password'),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _row(String k, String v) => v.isEmpty
      ? const SizedBox()
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 110, child: Text(k, style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600))),
            Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
        );

  @override
  Widget build(BuildContext context) {
    final u = s.me!;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, 'My Profile'),
      body: ListenableBuilder(
        listenable: crm,
        builder: (_, __) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 140), children: [
          Tile(
            color: butter,
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              Container(
                width: 58, height: 58, alignment: Alignment.center,
                decoration: const BoxDecoration(color: ink, shape: BoxShape.circle),
                child: Text(u.name.isEmpty ? '?' : u.name[0].toUpperCase(), style: const TextStyle(color: paper, fontSize: 26, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -.3)),
                Text(u.roleLabel.isNotEmpty ? u.roleLabel : (roleLabels[u.role] ?? u.role), style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
              ])),
            ]),
          ),
          const SectionTitle('Details'),
          _row('Email', u.email),
          _row('Username', u.username),
          _row('Designation', u.designation),
          _row('Department', u.department),
          _row('Contact', u.contact),
          _row('Joined', u.joining),
          _row('Employment', u.employment),
          const SectionTitle('Account'),
          ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.lock_outline), title: const Text('Change password', style: TextStyle(fontWeight: FontWeight.w700)), trailing: const Icon(Icons.chevron_right), onTap: () => _password(context)),
          const SectionTitle('Display'),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Dark mode', style: TextStyle(fontWeight: FontWeight.w700)), value: crm.darkMode, activeThumbColor: brand, onChanged: (v) => crm.setPref(dark: v)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Larger text', style: TextStyle(fontWeight: FontWeight.w700)), value: crm.largeText, activeThumbColor: brand, onChanged: (v) => crm.setPref(large: v)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Reduce motion', style: TextStyle(fontWeight: FontWeight.w700)), value: crm.reduceMotion, activeThumbColor: brand, onChanged: (v) => crm.setPref(motion: v)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Shift & break reminders', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Nudge 10 min before shift, alert when break is over'),
            value: s.remindersOn, activeThumbColor: brand,
            onChanged: (v) async {
              final ok = await s.setReminders(v);
              if (!ok && context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Allow notifications for SIS CRM in phone settings')));
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('App lock', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Ask for fingerprint, face or screen lock when opening the app'),
            value: s.appLock, activeThumbColor: brand,
            onChanged: (v) async {
              final msg = ScaffoldMessenger.of(context);
              if (v) {
                if (!await lockAvailable()) {
                  msg.showSnackBar(const SnackBar(content: Text('Set a screen lock or fingerprint in phone settings first')));
                  return;
                }
                if (!await askUnlock('Turn on app lock')) return;
              }
              await s.setAppLock(v);
            },
          ),
          const SectionTitle('Data'),
          ListTile(
            contentPadding: EdgeInsets.zero, leading: const Icon(Icons.file_download_outlined),
            title: const Text('Copy my attendance (CSV)', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Paste into email, WhatsApp or a spreadsheet'),
            onTap: () => copyCsv(context, 'Attendance', attendanceRows(s, s.attendance.where((a) => a.userId == u.id))),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50), foregroundColor: ink, side: const BorderSide(color: ink, width: 1.4), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            onPressed: s.logout, icon: const Icon(Icons.logout_rounded), label: const Text('Sign out', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}
