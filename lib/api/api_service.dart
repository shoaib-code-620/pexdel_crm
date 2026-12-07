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
  Future<AppUser> login(String email, String password) async {
    final r = _d(await c.post(Endpoints.login, {'email': email, 'password': password}));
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

  Future<void> changePassword(String current, String next) =>
      c.post(Endpoints.changePassword, {'current_password': current, 'password': next, 'password_confirmation': next});

  // ---- users (admin)
  Future<List<AppUser>> users() async => _list(await c.get(Endpoints.users)).map((j) => _user(j, j['permissions'])).toList();

  // ---- attendance (the server records the time; occurredAt is only sent for actions queued offline)
  Map<String, dynamic>? _at(DateTime? at) => at == null ? null : {'occurred_at': at.toUtc().toIso8601String()};
  Future<void> clockIn([DateTime? at]) => c.post(Endpoints.clockIn, _at(at));
  Future<void> clockOut([DateTime? at]) => c.post(Endpoints.clockOut, _at(at));
  Future<void> startBreak([DateTime? at]) => c.post(Endpoints.breakStart, _at(at));
  Future<void> endBreak([DateTime? at]) => c.post(Endpoints.breakEnd, _at(at));

  Future<List<Attendance>> attendance({String? from, String? to, String? userId, String? date}) async => _list(await c.get(
        Endpoints.attendanceMine,
        query: {if (from != null) 'from': from, if (to != null) 'to': to, if (userId != null) 'user_id': userId, if (date != null) 'date': date},
      )).map(_attendance).toList();

  // ---- announcements
  Future<List<Announcement>> announcements() async => _list(await c.get(Endpoints.announcements)).map(_announcement).toList();
  Future<void> postAnnouncement(String title, String body) => c.post(Endpoints.announcements, {'title': title, 'body': body});
  Future<void> deleteAnnouncement(String id) => c.delete(Endpoints.announcement(id));

  // ---- notifications
  Future<List<AppNotification>> notifications() async => _list(await c.get(Endpoints.notifications)).map(_notification).toList();
  Future<void> sendNotification(String title, String body, {String? toUserId}) =>
      c.post(Endpoints.notifications, {'title': title, 'body': body, if (toUserId != null) 'user_id': toUserId});
  Future<void> markAllRead() => c.post(Endpoints.notificationsReadAll);

  /// Register this phone's FCM token so the backend can push to it.
  Future<void> registerDevice(String fcmToken, String platform) =>
      c.post(Endpoints.deviceToken, {'token': fcmToken, 'platform': platform});

  // ---- JSON -> model mapping (the only place field names matter)
  AppUser _user(dynamic j, [dynamic perms]) => AppUser(
        id: '${j['id']}', name: '${j['name']}', email: '${j['email'] ?? ''}', password: '',
        role: '${j['role'] ?? 'agent'}',
        username: '${j['username'] ?? ''}', designation: '${j['designation'] ?? ''}', department: '${j['department'] ?? ''}',
        contact: '${j['contact'] ?? ''}', joining: '${j['joining'] ?? ''}', employment: '${j['employment'] ?? 'Probation'}',
        disableMessage: '${j['disable_message'] ?? ''}',
        salary: double.tryParse('${j['salary'] ?? 0}') ?? 0,
        active: j['active'] == null ? true : (j['active'] == true || j['active'] == 1),
        perms: [for (final p in (perms ?? j['permissions'] ?? const []) as List) '$p'],
      );

  Attendance _attendance(dynamic j) => Attendance(
        id: '${j['id']}', userId: '${j['user_id']}',
        date: '${j['date']}'.substring(0, 10),
        clockIn: DateTime.parse('${j['clock_in']}').toLocal(),
        clockOut: j['clock_out'] == null ? null : DateTime.parse('${j['clock_out']}').toLocal(),
        breaks: ((j['breaks'] ?? []) as List)
            .map((b) => BreakEntry(DateTime.parse('${b['start']}').toLocal(), b['end'] == null ? null : DateTime.parse('${b['end']}').toLocal()))
            .toList(),
      );

  Announcement _announcement(dynamic j) => Announcement(
        id: '${j['id']}', title: '${j['title']}', body: '${j['body'] ?? ''}',
        createdAt: DateTime.parse('${j['created_at']}').toLocal());

  AppNotification _notification(dynamic j) => AppNotification(
        id: '${j['id']}', title: '${j['title']}', body: '${j['body'] ?? ''}',
        toUserId: j['user_id']?.toString(), createdAt: DateTime.parse('${j['created_at']}').toLocal(),
        readBy: (j['read'] == true || j['read_at'] != null) ? ['me'] : []);
}
