import '../models.dart';
import 'api_client.dart';
import 'api_config.dart';

/// One typed method per backend action. Request fields and the JSON parsing
/// below are ASSUMPTIONS: adjust them to the real API docs. The screens never
/// see raw JSON, so nothing outside this file needs to change.
class ApiService {
  ApiService(this.c);
  final ApiClient c;

  // Unwrap `{ "data": ... }` if the backend wraps responses, otherwise use as is.
  dynamic _d(dynamic r) => r is Map && r.containsKey('data') ? r['data'] : r;
  List _list(dynamic r) => (_d(r) as List?) ?? [];

  // ---- auth
  /// Returns the signed-in user and stores the token.
  Future<AppUser> login(String email, String password) async {
    final r = await c.post(Endpoints.login, {'email': email, 'password': password});
    final token = (r['token'] ?? r['access_token'] ?? _d(r)?['token'])?.toString();
    if (token == null) throw ApiException('Login response had no token');
    await c.setToken(token);
    return _user(r['user'] ?? _d(r)['user']);
  }

  Future<AppUser> me() async => _user(_d(await c.get(Endpoints.me)));

  Future<void> logout() async {
    try {
      await c.post(Endpoints.logout);
    } finally {
      await c.setToken(null);
    }
  }

  // ---- users (admin)
  Future<List<AppUser>> users() async => _list(await c.get(Endpoints.users)).map(_user).toList();

  Future<void> createUser(AppUser u) => c.post(Endpoints.users, {
        'name': u.name, 'email': u.email, 'password': u.password, 'role': u.role, 'salary': u.salary, 'active': u.active,
      });

  Future<void> updateUser(AppUser u) => c.put(Endpoints.user(u.id), {
        'name': u.name, 'email': u.email, 'password': u.password, 'role': u.role, 'salary': u.salary, 'active': u.active,
      });

  Future<void> deleteUser(String id) => c.delete(Endpoints.user(id));

  // ---- attendance
  Future<Attendance?> today() async {
    final r = _d(await c.get(Endpoints.attendanceToday));
    return r == null ? null : _attendance(r);
  }

  Future<void> clockIn() => c.post(Endpoints.clockIn);
  Future<void> clockOut() => c.post(Endpoints.clockOut);
  Future<void> startBreak() => c.post(Endpoints.breakStart);
  Future<void> endBreak() => c.post(Endpoints.breakEnd);

  Future<List<Attendance>> myAttendance() async => _list(await c.get(Endpoints.attendanceMine)).map(_attendance).toList();

  Future<List<Attendance>> allAttendance({String? date, String? userId}) async => _list(await c.get(
        Endpoints.attendanceAll,
        query: {if (date != null) 'date': date, if (userId != null) 'user_id': userId},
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
  AppUser _user(dynamic j) => AppUser(
        id: '${j['id']}', name: '${j['name']}', email: '${j['email']}', password: '',
        role: '${j['role']}'.toLowerCase().contains('admin') ? 'admin' : 'employee',
        salary: double.tryParse('${j['salary'] ?? 0}') ?? 0,
        active: j['active'] == null ? true : (j['active'] == true || j['active'] == 1),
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
