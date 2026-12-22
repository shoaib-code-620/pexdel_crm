import 'package:intl/intl.dart';
import 'dart:io' show Platform;
import '../models.dart';
import 'api_client.dart';
import 'api_config.dart';

/// One typed method per backend action. Field names and JSON shapes follow the contract in
/// DEVELOPER_PROMPT.md. When the real API docs arrive, only this file should need changes:
/// the screens never see raw JSON.
class ApiService {
  ApiService(this.c);
  final ApiClient c;

  /// Unwrap `{ "ok": true, "data": ... }` (or a bare `{ "data": ... }`), otherwise use as is.
  dynamic _d(dynamic r) => r is Map && r.containsKey('data') ? r['data'] : r;
  List _list(dynamic r) {
    final d = _d(r);
    if (d is List) return d;
    if (d is Map && d['items'] is List) return d['items'] as List;
    return [];
  }

  // ---- auth
  /// Returns the signed-in user (with their permission keys) and stores the token.
  Future<AppUser> login(String login, String password) async {
    final r = _d(await c.post(Endpoints.login, {
      'login': login,
      'password': password,
      'device_name': 'SIS CRM app',
      'platform': Platform.isIOS ? 'ios' : 'android',
    }));
    final token = (r is Map ? (r['token'] ?? r['access_token']) : null)?.toString();
    if (token == null) throw ApiException('Login response had no token');
    await c.setToken(token);
    return _user(r['user'], r['permissions']);
  }

  Future<AppUser> me() async {
    final r = _d(await c.get(Endpoints.me));
    return _user(r['user'] ?? r, r['permissions']);
  }

  Future<void> logout() async {
    try {
      await c.post(Endpoints.logout);
    } finally {
      await c.setToken(null);
    }
  }

  // ---- users (admin; not in batch 1 yet)
  Future<List<AppUser>> users() async {
    final d = _d(await c.get('/web/admin/users'));
    final rows = d is Map && d['users'] is List ? d['users'] as List : const [];
    return [
      for (final j in rows)
        if (j is Map)
          _user({
            ...j,
            'role_label': j['custom_role'] is Map ? j['custom_role']['name'] : null,
            'designation': j['employee_profile'] is Map ? j['employee_profile']['designation'] : null,
            'department': j['employee_profile'] is Map ? j['employee_profile']['department'] : null,
            'contact': j['employee_profile'] is Map ? j['employee_profile']['contact_no'] : null,
            'salary': j['monthly_salary'],
          })..active = j['is_active'] != 0 && j['is_active'] != false,
    ];
  }

  /// Owner only. null when the server holds only a one-way hash for that person.
  Future<Map<String, String?>> passwords() async {
    final d = _d(await c.get('/users/passwords'));
    return {for (final e in (d is List ? d : const [])) if (e is Map) '${e['user_id']}': e['password']?.toString()};
  }

  // ---- attendance (the server records the time; occurredAt is only sent for actions queued offline)
  Map<String, dynamic> _at(DateTime? at, [Map<String, dynamic>? more]) =>
      {if (at != null) 'occurred_at': _iso(at), ...?more};

  /// ISO-8601 with the phone's offset, e.g. 2026-12-07T19:05:00+05:00.
  String _iso(DateTime t) {
    final l = t.toLocal();
    final o = l.timeZoneOffset;
    final sign = o.isNegative ? '-' : '+';
    String two(int n) => n.toString().padLeft(2, '0');
    final d = '${l.year}-${two(l.month)}-${two(l.day)}T${two(l.hour)}:${two(l.minute)}:${two(l.second)}';
    return '$d$sign${two(o.inHours.abs())}:${two(o.inMinutes.abs() % 60)}';
  }

  Future<void> clockIn([DateTime? at]) => c.post(Endpoints.clockIn, _at(at));
  Future<void> clockOut([DateTime? at]) => c.post(Endpoints.clockOut, _at(at));
  Future<void> startBreak(String type, [DateTime? at]) => c.post(Endpoints.breakStart, _at(at, {'type': type}));
  Future<void> endBreak([DateTime? at]) => c.post(Endpoints.breakEnd, _at(at));
  Future<void> breakAppeal(String type) => c.post(Endpoints.breakAppeal, {'type': type});

  /// Clock-in window, shift and which breaks are allowed right now.
  /// Month summary counted exactly like the website's salary sheet.
  Future<Map<String, dynamic>?> summary(String month, {String? userId}) async {
    final r = _d(await c.get(Endpoints.attendanceSummary, query: {'month': month, if (userId != null) 'user_id': userId}));
    return r is Map ? Map<String, dynamic>.from(r) : null;
  }

  Future<TodayInfo> today() async {
    final r = _d(await c.get(Endpoints.attendanceToday));
    if (r is! Map) return TodayInfo();
    final w = r['clock_window'] is Map ? r['clock_window'] as Map : const {};
    final b = r['breaks'] is Map ? r['breaks'] as Map : const {};
    final sh = r['shift'] is Map ? r['shift'] as Map : const {};
    DateTime? t(dynamic v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();
    return TodayInfo(
      state: '${r['state'] ?? ''}',
      windowOpen: w['open'] != false,
      windowMessage: '${w['message'] ?? ''}',
      opensAt: t(w['opens_at']), closesAt: t(w['closes_at']), autoClockOutAt: t(r['auto_clock_out_at']),
      shiftName: '${sh['name'] ?? ''}',
      breaksAllowed: b['allowed'] != false,
      options: [for (final o in (b['next_options'] as List? ?? const [])) BreakOption('${o['type']}', o['needs_approval'] == true, o['approval']?.toString())],
    );
  }

  /// Mine by default. [all] lists everyone (needs the attendance permission).
  Future<List<Attendance>> attendance({String? from, String? to, bool all = false}) async => _list(await c.get(
        Endpoints.attendanceMine,
        query: {if (from != null) 'from': from, if (to != null) 'to': to, if (all) 'scope': 'all', 'per_page': '100'},
      )).map(_attendance).toList();

  // ---- announcements
  Future<List<Announcement>> announcements() async => _list(await c.get(Endpoints.announcements, query: {'per_page': '50'})).map(_announcement).toList();
  Future<void> postAnnouncement(String title, String body) => c.post(Endpoints.announcements, {'title': title, 'body': body, 'notify': true});
  Future<void> deleteAnnouncement(String id) => c.delete(Endpoints.announcement(id));

  // ---- notifications
  Future<List<AppNotification>> notifications() async => _list(await c.get(Endpoints.notifications, query: {'per_page': '50'})).map(_notification).toList();
  Future<void> sendNotification(String title, String body, {String? toUserId}) =>
      c.post(Endpoints.sendNotification, {'title': title, 'message': body, if (toUserId != null) 'user_id': int.tryParse(toUserId) ?? toUserId});
  Future<void> markAllRead() => c.post(Endpoints.notificationsReadAll, {'all': true});

  Future<void> changePassword(String current, String next) =>
      c.post(Endpoints.changePassword, {'current_password': current, 'password': next, 'password_confirmation': next});

  /// Register this phone's FCM token so the backend can push to it.
  Future<void> registerDevice(String fcmToken, String platform) =>
      c.post(Endpoints.deviceToken, {'fcm_token': fcmToken, 'platform': platform, 'app_version': '1.0.0'});

  /// Stop pushes to this phone (call while still signed in).
  Future<void> unregisterDevice(String fcmToken) => c.delete(Endpoints.deviceToken, {'fcm_token': fcmToken});

  // ---- JSON -> model mapping (the only place field names matter)
  AppUser _user(dynamic j, [dynamic perms]) => AppUser(
        id: '${j['id']}', name: '${j['name']}', email: '${j['email'] ?? ''}', password: '',
        role: '${j['role'] ?? 'agent'}', roleLabel: '${j['role_label'] ?? ''}', strict: true,
        username: '${j['username'] ?? ''}', designation: '${j['designation'] ?? ''}', department: '${j['department'] ?? ''}',
        contact: '${j['contact'] ?? ''}', joining: '${j['joining'] ?? ''}', employment: '',
        disableMessage: '${j['disable_message'] ?? ''}',
        salary: double.tryParse('${j['salary'] ?? 0}') ?? 0,
        active: j['active'] == null ? true : (j['active'] == true || j['active'] == 1),
        perms: [for (final p in (perms ?? j['permissions'] ?? const []) as List) '$p'],
      );

  Attendance _attendance(dynamic j) => Attendance(
        id: '${j['id']}', userId: '${j['user_id']}',
        userName: '${j['user_name'] ?? (j['user'] is Map ? j['user']['name'] : '') ?? ''}',
        date: '${j['date']}'.substring(0, 10),
        clockIn: DateTime.parse('${j['clock_in']}').toLocal(),
        clockOut: j['clock_out'] == null ? null : DateTime.parse('${j['clock_out']}').toLocal(),
        breaks: ((j['breaks'] ?? []) as List)
            .map((b) => BreakEntry(DateTime.parse('${b['start']}').toLocal(), b['end'] == null ? null : DateTime.parse('${b['end']}').toLocal(), '${b['type'] ?? ''}'))
            .toList(),
      );

  /// A date the app cannot read must never stop the rest of the refresh.
  DateTime _when(dynamic v) {
    final d = DateTime.tryParse('$v');
    if (d != null) return d.toLocal();
    try {
      return DateFormat('d MMM yyyy, hh:mm a', 'en_US').parse('$v'); // the website's "19 Dec 2026, 12:35 AM"
    } on FormatException {
      return DateTime.now();
    }
  }

  Announcement _announcement(dynamic j) => Announcement(
        id: '${j['id']}', title: '${j['title']}', body: '${j['body'] ?? ''}',
        createdAt: _when(j['created_at'] ?? j['date'] ?? j['published_at'] ?? j['when']));

  AppNotification _notification(dynamic j) => AppNotification(
        id: '${j['id']}', title: '${j['title']}', body: '${j['message'] ?? j['body'] ?? ''}',
        toUserId: j['user_id']?.toString(), createdAt: _when(j['created_at'] ?? j['date'] ?? j['published_at'] ?? j['when']),
        readBy: (j['read'] == true || j['read_at'] != null) ? ['me'] : []);
}
