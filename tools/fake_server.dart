// A stand-in for the SIS CRM mobile API (batch 1), following the developer's openapi.yaml.
// In memory only: restart to reset. For testing the app without touching the live CRM.
//
//   dart run tools/fake_server.dart            (listens on 8080)
//   adb reverse tcp:8080 tcp:8080
//   flutter build apk --release --target-platform android-arm64 --dart-define=USE_API=true
//
// Test helpers (fake only): GET /_test/window?open=0|1   open/close the clock-in window
//                           GET /_test/approve?user=2&type=short_1   approve a short break
import 'dart:convert';
import 'dart:io';
import 'package:sis_attendance/access.dart';

class U {
  final int id;
  final String name, email, username, role, label, dept, desig;
  String password;
  final double salary;
  U(this.id, this.name, this.email, this.username, this.password, this.role, this.salary, {this.label = '', this.dept = '', this.desig = ''});
  List<String> get perms => role == 'superadmin' ? allPerms.map((p) => p.key).toList() : defaultPerms(role);
  bool get hasBreaks => const ['agent', 'closer', 'support_agent', 'support_manager'].contains(role);
  Map<String, dynamic> json() => {
        'id': id, 'name': name, 'username': username, 'email': email, 'role': role,
        'role_label': label.isEmpty ? (roleLabels[role] ?? role) : label,
        'is_sales_floor': const ['agent', 'closer'].contains(role), 'designation': desig, 'department': dept,
        'salary': salary, 'active': true, 'disable_message': null,
      };
}

final users = [
  U(1, 'Owner', 'admin@sis.com', 'owner', 'Admin@123', 'superadmin', 0),
  U(2, 'Demo Employee', 'user@sis.com', 'demo', 'User@123', 'agent', 50000, dept: 'Sales', desig: 'Sales Agent'),
  U(3, 'Demo Closer', 'closer@sis.com', 'closer', 'User@123', 'closer', 70000, dept: 'Sales', desig: 'Closer'),
  U(4, 'Demo HR', 'hr@sis.com', 'hr', 'User@123', 'hr', 80000, dept: 'HR', desig: 'HR Manager'),
  U(5, 'Demo Floor Manager', 'floor@sis.com', 'floor', 'User@123', 'floor_manager', 90000, dept: 'Sales', desig: 'Floor Manager'),
  U(6, 'Web Dev', 'web@sis.com', 'webdev', 'User@123', 'agent', 60000, label: 'Web Developer', dept: 'IT', desig: 'Web Developer'),
];

final tokens = <String, int>{};
final att = <Map<String, dynamic>>[];
final ann = <Map<String, dynamic>>[];
final notes = <Map<String, dynamic>>[];
final approvals = <String, String>{}; // "userId:type" -> pending | approved
var seq = 100;
var windowOpen = true;

String iso(DateTime d) {
  final l = d.toLocal();
  String t(int n) => n.toString().padLeft(2, '0');
  final o = l.timeZoneOffset;
  return '${l.year}-${t(l.month)}-${t(l.day)}T${t(l.hour)}:${t(l.minute)}:${t(l.second)}${o.isNegative ? '-' : '+'}${t(o.inHours.abs())}:${t(o.inMinutes.abs() % 60)}';
}

String day(DateTime d) => iso(d).substring(0, 10);
Map<String, dynamic> ok(Object? data, [String message = '', Map<String, dynamic>? meta]) => {'ok': true, 'data': data, 'message': message, if (meta != null) 'meta': meta};
Map<String, dynamic> fail(String msg, {Map<String, dynamic>? errors, String? code}) => {'ok': false, 'message': msg, if (errors != null) 'errors': errors, if (code != null) 'code': code};

Future<void> send(HttpResponse r, int code, Object body) async {
  r.statusCode = code;
  r.headers.contentType = ContentType.json;
  r.write(jsonEncode(body));
  await r.close();
}

Future<void> main() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 8080);
  stdout.writeln('Fake SIS API on http://127.0.0.1:8080/api/v1  (Ctrl+C to stop)');
  await for (final req in server) {
    try {
      await handle(req);
    } catch (e, s) {
      stdout.writeln('ERROR $e\n$s');
      await send(req.response, 500, fail('Server error'));
    }
  }
}

Map<String, dynamic> record(Map<String, dynamic> a) {
  final out = a['clock_out'] != null ? DateTime.parse(a['clock_out']) : DateTime.now();
  final br = (a['breaks'] as List).fold<int>(0, (s, b) => s + (b['minutes'] as int? ?? 0));
  return {
    ...a,
    'status': a['clock_out'] != null ? 'clocked_out' : ((a['breaks'] as List).isNotEmpty && (a['breaks'] as List).last['end'] == null ? 'on_break' : 'clocked_in'),
    'day_status': 'present',
    'worked_minutes': out.difference(DateTime.parse(a['clock_in'])).inMinutes - br,
    'source': 'mobile',
  };
}

Future<void> handle(HttpRequest req) async {
  final path = req.uri.path.replaceFirst(RegExp(r'^/(crm/)?api/v1'), '');
  final m = req.method;
  final q = req.uri.queryParameters;
  final raw = await utf8.decoder.bind(req).join();
  final body = raw.isEmpty ? <String, dynamic>{} : (jsonDecode(raw) as Map<String, dynamic>);
  stdout.writeln('$m $path${req.uri.hasQuery ? '?${req.uri.query}' : ''}');

  if (req.headers.value('X-Fail') == '1') return send(req.response, 500, fail('Simulated server error'));
  if (q['slow'] == '1') await Future.delayed(const Duration(seconds: 3));

  // fake-only helpers
  if (path == '/_test/window') {
    windowOpen = q['open'] != '0';
    return send(req.response, 200, ok({'window_open': windowOpen}));
  }
  if (path == '/_test/approve') {
    approvals['${q['user']}:${q['type']}'] = 'approved';
    return send(req.response, 200, ok(approvals));
  }

  if (m == 'GET' && (path == '' || path == '/')) return send(req.response, 200, ok({'name': 'SIS CRM mobile API (fake)', 'version': 'v1', 'server_time': iso(DateTime.now()), 'timezone': 'Asia/Karachi'}));

  if (m == 'POST' && path == '/auth/login') {
    final l = '${body['login'] ?? ''}'.toLowerCase();
    final u = users.where((u) => (u.email.toLowerCase() == l || u.username.toLowerCase() == l) && u.password == body['password']).firstOrNull;
    if (l.isEmpty || '${body['password'] ?? ''}'.isEmpty) return send(req.response, 422, fail('The login field is required.', errors: {'login': ['The login field is required.']}));
    if (u == null) {
      return send(req.response, 401, fail('The provided credentials do not match our records.', errors: {'login': ['The provided credentials do not match our records.']}, code: 'bad_credentials'));
    }
    final t = 'tok_${u.id}_${DateTime.now().microsecondsSinceEpoch}';
    tokens[t] = u.id;
    return send(req.response, 200, ok({
      'token': t, 'token_type': 'Bearer', 'expires_at': iso(DateTime.now().add(const Duration(days: 90))),
      'user': u.json(), 'permissions': u.perms,
      'company': {'id': 1, 'name': 'Systematic IT Solutions', 'slug': 'systematic'},
      'server_time': iso(DateTime.now()), 'timezone': 'Asia/Karachi',
    }, 'Signed in.'));
  }

  final auth = (req.headers.value('Authorization') ?? '').replaceFirst('Bearer ', '');
  if (auth.isEmpty) return send(req.response, 401, fail('Please sign in.', code: 'no_token'));
  final me = users.where((u) => u.id == tokens[auth]).firstOrNull;
  if (me == null) return send(req.response, 401, fail('Your session has ended. Please sign in again.', code: 'token_invalid'));
  bool can(String p) => me.role == 'superadmin' || me.perms.contains(p);

  if (m == 'POST' && path == '/auth/logout') {
    tokens.remove(auth);
    return send(req.response, 200, ok(null, 'Signed out.'));
  }
  if (m == 'GET' && path == '/me') {
    return send(req.response, 200, ok({'user': me.json(), 'permissions': me.perms, 'company': {'id': 1, 'name': 'Systematic IT Solutions'}, 'server_time': iso(DateTime.now()), 'timezone': 'Asia/Karachi'}));
  }
  if (m == 'POST' && path == '/me/password') {
    if (body['current_password'] != me.password) return send(req.response, 422, fail('The provided password does not match your current password.', errors: {'current_password': ['The provided password does not match your current password.']}));
    if ('${body['password'] ?? ''}'.length < 8) return send(req.response, 422, fail('The password field must be at least 8 characters.', errors: {'password': ['The password field must be at least 8 characters.']}));
    if (body['password'] != body['password_confirmation']) return send(req.response, 422, fail('The password confirmation does not match.', errors: {'password': ['The password confirmation does not match.']}));
    me.password = body['password'];
    return send(req.response, 200, ok(null, 'Password updated successfully!'));
  }
  if (path == '/devices') {
    if (m == 'POST') return send(req.response, 201, ok({'id': 3, 'platform': body['platform']}, 'Device registered.'));
    if (m == 'DELETE') return send(req.response, 200, ok(null, 'Device removed.'));
  }

  // ---- attendance
  final today = day(DateTime.now());
  Map<String, dynamic>? mine() => att.where((a) => a['user_id'] == me.id && a['date'] == today).firstOrNull;
  DateTime at() => body['occurred_at'] != null ? DateTime.parse(body['occurred_at']) : DateTime.now();
  String sOf(int n) => n.toString();

  List<Map<String, dynamic>> nextOptions(Map<String, dynamic> rec) {
    final taken = (rec['breaks'] as List).map((b) => b['type']).toSet();
    final out = <Map<String, dynamic>>[];
    Map<String, dynamic> opt(String t) {
      final needs = t.startsWith('short');
      final ap = needs ? (approvals['${me.id}:$t'] ?? 'none') : null;
      return {'type': t, 'needs_approval': needs, 'approval': ap};
    }
    if (!taken.contains('short_1') && !taken.contains('half_1')) {
      out..add(opt('short_1'))..add(opt('half_1'));
    } else if (!taken.contains('short_2') && !taken.contains('half_2')) {
      out..add(opt('short_2'))..add(opt('half_2'));
    } else if (!taken.contains('short_3')) {
      out.add(opt('short_3'));
    }
    return out;
  }

  if (m == 'GET' && path == '/attendance/today') {
    if (me.role == 'superadmin') return send(req.response, 403, fail('The owner account does not clock in.'));
    final r = mine();
    final now = DateTime.now();
    final open = DateTime(now.year, now.month, now.day, 19);
    final close = DateTime(now.year, now.month, now.day, 20);
    return send(req.response, 200, ok({
      'attendance': r == null ? null : record(r),
      'state': r == null ? 'not_clocked_in' : record(r)['status'],
      'clock_window': {'open': windowOpen, 'opens_at': iso(open), 'closes_at': iso(close), 'message': windowOpen ? '' : 'Clock in opens at 7:00 PM.'},
      'shift': {'id': 1, 'name': 'Evening Shift', 'start_time': '19:00:00', 'end_time': '20:00:00', 'grace_minutes': 10, 'crosses_midnight': false},
      'auto_clock_out_at': iso(close),
      'breaks': {
        'allowed': me.hasBreaks,
        'on_break': r != null && (r['breaks'] as List).isNotEmpty && (r['breaks'] as List).last['end'] == null,
        'next_options': r == null || !me.hasBreaks ? [] : nextOptions(r),
      },
      'server_time': iso(now),
    }));
  }
  if (m == 'POST' && path == '/attendance/clock-in') {
    if (me.role == 'superadmin') return send(req.response, 403, fail('The owner account does not clock in.'));
    if (!windowOpen) return send(req.response, 422, fail('Clock in opens at 7:00 PM.'));
    if (mine() != null) return send(req.response, 422, fail('You are already clocked in for today.'));
    final t = at();
    if (t.isAfter(DateTime.now().add(const Duration(minutes: 1))) || DateTime.now().difference(t).inHours >= 24) {
      return send(req.response, 422, fail('This was recorded more than 24 hours ago and can no longer be sent. Ask HR to correct it.', errors: {'occurred_at': ['Invalid']}));
    }
    att.add({'id': seq++, 'user_id': me.id, 'user_name': me.name, 'date': day(t), 'clock_in': iso(t), 'clock_out': null, 'breaks': <Map<String, dynamic>>[]});
    return send(req.response, 200, ok({'attendance': record(att.last), 'state': 'clocked_in', 'recorded_at': iso(t), 'offline': body['occurred_at'] != null}, 'Clocked in successfully!'));
  }
  if (m == 'POST' && path.startsWith('/attendance/')) {
    final r = mine();
    final list = r?['breaks'] as List?;
    final onBreak = list != null && list.isNotEmpty && list.last['end'] == null;
    if (path == '/attendance/clock-out') {
      if (r == null || r['clock_out'] != null) return send(req.response, 422, fail('Cannot clock out. Ensure you are clocked in first.'));
      if (onBreak) return send(req.response, 422, fail('You are on a break. End your break before clocking out.', code: 'on_break'));
      r['clock_out'] = iso(at());
      return send(req.response, 200, ok({'attendance': record(r), 'state': 'clocked_out', 'recorded_at': iso(at()), 'offline': body['occurred_at'] != null}, 'Clocked out successfully!'));
    }
    if (path == '/attendance/break/start') {
      if (!me.hasBreaks) return send(req.response, 403, fail('Only agents/closers and support staff can start breaks.'));
      if (r == null || r['clock_out'] != null) return send(req.response, 422, fail('Cannot start break. Ensure you are clocked in first.'));
      final type = '${body['type'] ?? ''}';
      if (!nextOptions(r).any((o) => o['type'] == type)) return send(req.response, 422, fail('Invalid break sequence requested.'));
      if (onBreak) return send(req.response, 422, fail('You are already on a break.'));
      if (type.startsWith('short') && approvals['${me.id}:$type'] != 'approved') {
        return send(req.response, 422, fail('This Short Break requires approval from Closer or Floor Manager.'));
      }
      list!.add({'id': seq++, 'type': type, 'start': iso(at()), 'end': null, 'minutes': 0});
      return send(req.response, 200, ok({'attendance': record(r), 'state': 'on_break', 'recorded_at': iso(at()), 'offline': false}, 'Break started.'));
    }
    if (path == '/attendance/break/end') {
      if (!onBreak) return send(req.response, 422, fail('Cannot end break. You are not currently on break.'));
      list.last['end'] = iso(at());
      list.last['minutes'] = at().difference(DateTime.parse(list.last['start'])).inMinutes;
      return send(req.response, 200, ok({'attendance': record(r!), 'state': 'clocked_in', 'recorded_at': iso(at()), 'offline': false}, 'Break ended.'));
    }
    if (path == '/attendance/break/appeal') {
      if (r == null) return send(req.response, 422, fail('Cannot request a break. Ensure you are clocked in first.'));
      final type = '${body['type'] ?? ''}';
      if (!nextOptions(r).any((o) => o['type'] == type && o['needs_approval'] == true)) return send(req.response, 422, fail('Invalid break sequence requested.'));
      approvals['${me.id}:$type'] = 'pending';
      return send(req.response, 200, ok({'status': 'pending'}, 'Break request submitted successfully.'));
    }
  }
  if (m == 'GET' && path == '/attendance') {
    final all = q['scope'] == 'all';
    if (all && !can('attendance')) return send(req.response, 403, fail('You do not have access to this section.', code: 'no_permission'));
    var l = att.where((a) => all || a['user_id'] == me.id);
    if (q['from'] != null) l = l.where((a) => (a['date'] as String).compareTo(q['from']!) >= 0);
    if (q['to'] != null) l = l.where((a) => (a['date'] as String).compareTo(q['to']!) <= 0);
    final rows = l.map(record).toList();
    return send(req.response, 200, ok(rows, '', {'page': 1, 'per_page': 100, 'total': rows.length, 'last_page': 1}));
  }
  if (m == 'GET' && path == '/attendance/summary') {
    final uid = int.tryParse(q['user_id'] ?? '') ?? me.id;
    if (uid != me.id && !can('attendance')) return send(req.response, 403, fail('You do not have access to this section.', code: 'no_permission'));
    final u = users.firstWhere((x) => x.id == uid, orElse: () => me);
    final present = att.where((a) => a['user_id'] == uid).length;
    final perDay = u.salary / 30;
    return send(req.response, 200, ok({
      'user_id': uid, 'month': q['month'] ?? today.substring(0, 7), 'currency': 'PKR', 'monthly_salary': u.salary, 'per_day': perDay,
      'working_days': 26, 'present_days': present, 'half_days': 0, 'absent_days': 0, 'leave_days': 0, 'late_days': 0,
      'late_deducted_days': 0, 'hours_worked': present * 8.0, 'net_salary': present * perDay,
    }));
  }

  // ---- announcements
  if (path == '/announcements') {
    if (m == 'GET') return send(req.response, 200, ok(ann, '', {'can_manage': can('users')}));
    if (m == 'POST') {
      if (!can('users')) return send(req.response, 403, fail('You do not have access to this section.', code: 'no_permission'));
      if ('${body['title'] ?? ''}'.trim().isEmpty) return send(req.response, 422, fail('The title field is required.', errors: {'title': ['The title field is required.']}));
      ann.insert(0, {'id': seq++, 'title': body['title'], 'body': body['body'] ?? '', 'is_pinned': body['is_pinned'] == true, 'author': me.name, 'created_at': iso(DateTime.now())});
      if (body['notify'] == true) notes.insert(0, {'id': 'n${seq++}', 'title': body['title'], 'message': body['body'] ?? '', 'user_id': null, 'type': 'info', 'created_at': iso(DateTime.now()), 'read_by': <int>[]});
      return send(req.response, 201, ok({'id': ann.first['id'], 'title': body['title']}, 'Announcement posted.'));
    }
  }
  if (m == 'DELETE' && path.startsWith('/announcements/')) {
    if (!can('users')) return send(req.response, 403, fail('You do not have access to this section.', code: 'no_permission'));
    final id = int.tryParse(path.split('/').last);
    final n = ann.length;
    ann.removeWhere((a) => a['id'] == id);
    return n == ann.length ? send(req.response, 404, fail('Not found.')) : send(req.response, 200, ok(null, 'Announcement removed.'));
  }

  // ---- notifications
  List<Map<String, dynamic>> mineNotes() => notes.where((n) => n['user_id'] == null || n['user_id'] == me.id).map((n) => {...n, 'read': (n['read_by'] as List).contains(me.id), 'read_at': null}).toList();
  if (m == 'GET' && path == '/notifications') {
    var l = mineNotes();
    final unread = l.where((n) => n['read'] != true).length;
    if (q['unread'] == 'true') l = l.where((n) => n['read'] != true).toList();
    return send(req.response, 200, ok(l, '', {'page': 1, 'per_page': 20, 'total': l.length, 'last_page': 1, 'unread_count': unread}));
  }
  if (m == 'POST' && path == '/notifications/read') {
    for (final n in notes.where((n) => n['user_id'] == null || n['user_id'] == me.id)) {
      if (body['all'] == true || ((body['ids'] as List?) ?? []).contains(n['id'])) (n['read_by'] as List).add(me.id);
    }
    return send(req.response, 200, ok({'unread_count': mineNotes().where((n) => n['read'] != true).length}, 'Marked as read.'));
  }
  if (m == 'POST' && path == '/admin/notifications/send') {
    if (!can('users')) return send(req.response, 403, fail('You do not have access to this section.', code: 'no_permission'));
    final uid = body['user_id'] == null ? null : int.tryParse('${body['user_id']}');
    final target = uid == null ? null : users.where((u) => u.id == uid).firstOrNull;
    if (uid != null && target == null) return send(req.response, 404, fail('Not found.'));
    notes.insert(0, {'id': 'n${seq++}', 'title': body['title'], 'message': body['message'] ?? '', 'user_id': uid, 'type': 'info', 'created_at': iso(DateTime.now()), 'read_by': <int>[]});
    return send(req.response, 200, ok(null, target == null ? 'Notification sent to everyone.' : 'Notification sent to ${target.name}.'));
  }

  return send(req.response, 404, fail('This endpoint does not exist.'));
}
