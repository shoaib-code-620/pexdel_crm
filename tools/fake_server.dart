// A stand-in for the CRM mobile API, following the contract in DEVELOPER_PROMPT.md.
// Everything is in memory: restart it to reset. For testing the app before the real API exists.
//
//   dart run tools/fake_server.dart            (listens on 8080)
//   adb reverse tcp:8080 tcp:8080              (so the phone's 127.0.0.1:8080 reaches this PC)
//   flutter build apk --release --target-platform android-arm64 --dart-define=USE_API=true
//
// Logins are the same demo accounts as the app. Try ?slow=1 or the header X-Fail:1 to see error handling.
import 'dart:convert';
import 'dart:io';
import 'package:sis_attendance/access.dart';

class U {
  final String id, name, email, role, dept, desig;
  String password;
  final double salary;
  bool active = true;
  String disable = '';
  U(this.id, this.name, this.email, this.password, this.role, this.salary, {this.dept = '', this.desig = ''});
  List<String> get perms => role == 'superadmin' ? allPerms.map((p) => p.key).toList() : defaultPerms(role);
  Map<String, dynamic> json() => {
        'id': id, 'name': name, 'email': email, 'role': role, 'salary': salary, 'active': active, 'department': dept,
        'designation': desig, 'disable_message': disable, 'permissions': perms,
      };
}

final users = [
  U('1', 'Owner', 'admin@sis.com', 'Admin@123', 'superadmin', 0),
  U('2', 'Demo Employee', 'user@sis.com', 'User@123', 'agent', 50000, dept: 'Sales', desig: 'Sales Agent'),
  U('3', 'Demo Closer', 'closer@sis.com', 'User@123', 'closer', 70000, dept: 'Sales', desig: 'Closer'),
  U('4', 'Demo HR', 'hr@sis.com', 'User@123', 'hr', 80000, dept: 'HR', desig: 'HR Manager'),
  U('5', 'Demo Floor Manager', 'floor@sis.com', 'User@123', 'floor_manager', 90000, dept: 'Sales', desig: 'Floor Manager'),
];

final tokens = <String, String>{}; // token -> user id
final att = <Map<String, dynamic>>[]; // id, user_id, date, clock_in, clock_out, breaks
final ann = <Map<String, dynamic>>[];
final notes = <Map<String, dynamic>>[]; // + read_by
var seq = 100;

String now() => DateTime.now().toUtc().toIso8601String();
String day(DateTime d) => d.toLocal().toIso8601String().substring(0, 10);

Future<void> send(HttpResponse r, int code, Object body) async {
  r.statusCode = code;
  r.headers.contentType = ContentType.json;
  r.write(jsonEncode(body));
  await r.close();
}

Map<String, dynamic> ok(Object? data) => {'ok': true, 'data': data, 'message': ''};
Map<String, dynamic> fail(String msg, [Map<String, dynamic>? errors]) => {'ok': false, 'message': msg, if (errors != null) 'errors': errors};

Future<void> main() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 8080);
  print('Fake SIS API on http://127.0.0.1:8080/api/v1  (Ctrl+C to stop)');
  await for (final req in server) {
    try {
      await handle(req);
    } catch (e, s) {
      print('ERROR $e\n$s');
      await send(req.response, 500, fail('Server error'));
    }
  }
}

Future<void> handle(HttpRequest req) async {
  final path = req.uri.path.replaceFirst('/api/v1', '');
  final m = req.method;
  final q = req.uri.queryParameters;
  final raw = await utf8.decoder.bind(req).join();
  final body = raw.isEmpty ? <String, dynamic>{} : (jsonDecode(raw) as Map<String, dynamic>);
  print('$m $path${req.uri.hasQuery ? '?${req.uri.query}' : ''}');

  if (req.headers.value('X-Fail') == '1') return send(req.response, 500, fail('Simulated server error'));
  if (q['slow'] == '1') await Future.delayed(const Duration(seconds: 3));

  // ---- login
  if (m == 'POST' && path == '/auth/login') {
    final u = users.where((u) => u.email == body['email'] && u.password == body['password']).firstOrNull;
    if (u == null) return send(req.response, 422, fail('Wrong email or password', {'email': ['These credentials do not match our records.']}));
    if (!u.active) return send(req.response, 403, fail(u.disable.isEmpty ? 'This account is deactivated' : u.disable));
    final t = 'tok_${u.id}_${DateTime.now().microsecondsSinceEpoch}';
    tokens[t] = u.id;
    return send(req.response, 200, ok({'token': t, 'user': u.json(), 'permissions': u.perms, 'server_time': now(), 'timezone': 'Asia/Karachi'}));
  }

  // ---- everything else needs a token
  final auth = req.headers.value('Authorization') ?? '';
  final me = users.where((u) => u.id == tokens[auth.replaceFirst('Bearer ', '')]).firstOrNull;
  if (me == null) return send(req.response, 401, fail('Unauthenticated'));
  bool can(String p) => me.role == 'superadmin' || me.perms.contains(p);

  if (m == 'POST' && path == '/auth/logout') {
    tokens.remove(auth.replaceFirst('Bearer ', ''));
    return send(req.response, 200, ok(null));
  }
  if (m == 'GET' && path == '/me') return send(req.response, 200, ok({'user': me.json(), 'permissions': me.perms}));

  // ---- attendance
  Map<String, dynamic>? todayRec(String uid) => att.where((a) => a['user_id'] == uid && a['date'] == day(DateTime.now())).firstOrNull;
  DateTime at() => body['occurred_at'] != null ? DateTime.parse(body['occurred_at']) : DateTime.now();

  if (m == 'POST' && path == '/attendance/clock-in') {
    if (todayRec(me.id) != null) return send(req.response, 422, fail('You are already clocked in today'));
    final t = at();
    att.add({'id': '${seq++}', 'user_id': me.id, 'date': day(t), 'clock_in': t.toUtc().toIso8601String(), 'clock_out': null, 'breaks': <Map<String, dynamic>>[]});
    return send(req.response, 200, ok(att.last));
  }
  final rec = todayRec(me.id);
  if (m == 'POST' && path.startsWith('/attendance/') && rec == null) return send(req.response, 422, fail('Clock in first'));
  if (m == 'POST' && path == '/attendance/break/start') {
    final b = rec!['breaks'] as List;
    if (rec['clock_out'] != null) return send(req.response, 422, fail('You have already clocked out'));
    if (b.isNotEmpty && b.last['end'] == null) return send(req.response, 422, fail('You are already on a break'));
    b.add({'start': at().toUtc().toIso8601String(), 'end': null});
    return send(req.response, 200, ok(rec));
  }
  if (m == 'POST' && path == '/attendance/break/end') {
    final b = rec!['breaks'] as List;
    if (b.isEmpty || b.last['end'] != null) return send(req.response, 422, fail('You are not on a break'));
    b.last['end'] = at().toUtc().toIso8601String();
    return send(req.response, 200, ok(rec));
  }
  if (m == 'POST' && path == '/attendance/clock-out') {
    if (rec!['clock_out'] != null) return send(req.response, 422, fail('You have already clocked out'));
    final b = rec['breaks'] as List;
    if (b.isNotEmpty && b.last['end'] == null) b.last['end'] = at().toUtc().toIso8601String();
    rec['clock_out'] = at().toUtc().toIso8601String();
    return send(req.response, 200, ok(rec));
  }
  if (m == 'GET' && path == '/attendance/today') return send(req.response, 200, ok(rec));
  if (m == 'GET' && path == '/attendance') {
    final uid = q['user_id'];
    if (uid != null && uid != me.id && !can('attendance')) return send(req.response, 403, fail('You do not have permission to see this'));
    if (uid == null && !can('attendance')) return send(req.response, 403, fail('You do not have permission to see this'));
    var l = att.where((a) => uid == null || a['user_id'] == uid);
    if (q['date'] != null) l = l.where((a) => a['date'] == q['date']);
    if (q['from'] != null) l = l.where((a) => (a['date'] as String).compareTo(q['from']!) >= 0);
    if (q['to'] != null) l = l.where((a) => (a['date'] as String).compareTo(q['to']!) <= 0);
    return send(req.response, 200, ok(l.toList()));
  }

  // ---- announcements
  if (path == '/announcements') {
    if (m == 'GET') return send(req.response, 200, ok(ann));
    if (m == 'POST') {
      if (!can('users')) return send(req.response, 403, fail('You do not have permission to do this'));
      if ('${body['title'] ?? ''}'.trim().isEmpty) return send(req.response, 422, fail('Title is required', {'title': ['The title field is required.']}));
      ann.insert(0, {'id': '${seq++}', 'title': body['title'], 'body': body['body'] ?? '', 'created_at': now()});
      notes.insert(0, {'id': '${seq++}', 'title': 'New announcement', 'body': body['title'], 'user_id': null, 'created_at': now(), 'read_by': <String>[]});
      return send(req.response, 200, ok(ann.first));
    }
  }
  if (m == 'DELETE' && path.startsWith('/announcements/')) {
    if (!can('users')) return send(req.response, 403, fail('You do not have permission to do this'));
    ann.removeWhere((a) => a['id'] == path.split('/').last);
    return send(req.response, 200, ok(null));
  }

  // ---- notifications
  if (path == '/notifications') {
    if (m == 'GET') {
      final mine = notes.where((n) => n['user_id'] == null || n['user_id'] == me.id).map((n) => {...n, 'read': (n['read_by'] as List).contains(me.id)}).toList();
      return send(req.response, 200, ok(mine));
    }
    if (m == 'POST') {
      if (!can('users')) return send(req.response, 403, fail('You do not have permission to do this'));
      notes.insert(0, {'id': '${seq++}', 'title': body['title'], 'body': body['body'] ?? '', 'user_id': body['user_id'], 'created_at': now(), 'read_by': <String>[]});
      return send(req.response, 200, ok(null));
    }
  }
  if (m == 'POST' && path == '/notifications/read') {
    for (final n in notes) {
      if (n['user_id'] == null || n['user_id'] == me.id) (n['read_by'] as List).add(me.id);
    }
    return send(req.response, 200, ok(null));
  }

  // ---- users, devices
  if (m == 'GET' && path == '/users') {
    if (!can('users')) return send(req.response, 403, fail('You do not have permission to do this'));
    return send(req.response, 200, ok(users.map((u) => u.json()).toList()));
  }
  if (m == 'POST' && path == '/me/password') {
    if (body['current_password'] != me.password) return send(req.response, 422, fail('Current password is wrong', {'current_password': ['Current password is wrong']}));
    if ('${body['password'] ?? ''}'.length < 6) return send(req.response, 422, fail('Use at least 6 characters', {'password': ['Too short']}));
    me.password = body['password'];
    return send(req.response, 200, ok(null));
  }
  if (m == 'POST' && path == '/devices') return send(req.response, 200, ok(null));

  return send(req.response, 404, fail('Not found'));
}
