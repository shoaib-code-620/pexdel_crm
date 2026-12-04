import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'access.dart';
import 'models.dart';

String dayKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String fmtDur(Duration d) => '${d.inHours}h ${(d.inMinutes % 60).toString().padLeft(2, '0')}m';

/// Single source of truth. Data lives in local storage for now; swap the
/// _load/_save methods for API or Firebase calls to go multi-device.
class AppStore extends ChangeNotifier {
  late SharedPreferences _p;
  List<AppUser> users = [];
  List<Attendance> attendance = [];
  List<Announcement> announcements = [];
  List<AppNotification> notifications = [];
  AppUser? me;

  /// Hook for a push provider (FCM). Called whenever a notification is created.
  void Function(AppNotification n)? onPush;

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    List<T> read<T>(String k, T Function(Map<String, dynamic>) f) =>
        (jsonDecode(_p.getString(k) ?? '[]') as List).map((e) => f(e as Map<String, dynamic>)).toList();
    users = read('users', AppUser.fromJson);
    attendance = read('att', Attendance.fromJson);
    announcements = read('ann', Announcement.fromJson);
    notifications = read('notif', AppNotification.fromJson);
    if (users.isEmpty) {
      users = [
        AppUser(id: 'u1', name: 'Owner', email: 'admin@sis.com', password: 'Admin@123', role: 'superadmin', username: 'owner'),
        AppUser(id: 'u2', name: 'Demo Employee', email: 'user@sis.com', password: 'User@123', role: 'agent', salary: 50000, username: 'demo', designation: 'Sales Agent', department: 'Sales', joining: '2026-06-01', perms: defaultPerms('agent')),
        AppUser(id: 'u3', name: 'Demo Closer', email: 'closer@sis.com', password: 'User@123', role: 'closer', salary: 70000, username: 'closer', designation: 'Closer', department: 'Sales', joining: '2026-03-01', employment: 'Permanent', perms: defaultPerms('closer')),
        AppUser(id: 'u4', name: 'Demo HR', email: 'hr@sis.com', password: 'User@123', role: 'hr', salary: 80000, username: 'hr', designation: 'HR Manager', department: 'HR', joining: '2026-01-10', employment: 'Permanent', perms: defaultPerms('hr')),
        AppUser(id: 'u5', name: 'Demo Floor Manager', email: 'floor@sis.com', password: 'User@123', role: 'floor_manager', salary: 90000, username: 'floor', designation: 'Floor Manager', department: 'Sales', joining: '2026-01-15', employment: 'Permanent', perms: defaultPerms('floor_manager')),
      ];
      _save();
    }
    var migrated = false;
    for (final u in users) {
      if (!u.isAdmin && u.perms.isEmpty) {
        u.perms = defaultPerms(u.role);
        migrated = true;
      }
    }
    if (migrated) _save();
    final id = _p.getString('me');
    me = users.where((u) => u.id == id).firstOrNull;
    notifyListeners();
  }

  void _save() {
    _p.setString('users', jsonEncode(users.map((e) => e.toJson()).toList()));
    _p.setString('att', jsonEncode(attendance.map((e) => e.toJson()).toList()));
    _p.setString('ann', jsonEncode(announcements.map((e) => e.toJson()).toList()));
    _p.setString('notif', jsonEncode(notifications.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  String _id() => DateTime.now().microsecondsSinceEpoch.toString();

  // ---- auth
  String? login(String email, String pw) {
    final u = users.where((u) => u.email.toLowerCase() == email.trim().toLowerCase() && u.password == pw).firstOrNull;
    if (u == null) return 'Wrong email or password';
    if (!u.active) return u.disableMessage.isNotEmpty ? u.disableMessage : 'This account is deactivated';
    me = u;
    _p.setString('me', u.id);
    notifyListeners();
    return null;
  }

  void logout() {
    me = null;
    _p.remove('me');
    notifyListeners();
  }

  // ---- users (admin)
  void saveUser(AppUser u) {
    if (!users.any((x) => x.id == u.id)) users.add(u);
    _save();
  }

  AppUser newUser(String name, String email, String pw, String role, double salary) =>
      AppUser(id: _id(), name: name, email: email, password: pw, role: role, salary: salary, perms: defaultPerms(role));

  void deleteUser(AppUser u) {
    users.remove(u);
    attendance.removeWhere((a) => a.userId == u.id);
    _save();
  }

  void touch() => _save();

  // ---- attendance
  Attendance? todayFor(String userId) =>
      attendance.where((a) => a.userId == userId && a.date == dayKey(DateTime.now())).firstOrNull;

  void clockIn() {
    if (me == null || todayFor(me!.id) != null) return;
    attendance.add(Attendance(id: _id(), userId: me!.id, date: dayKey(DateTime.now()), clockIn: DateTime.now()));
    _save();
  }

  void clockOut() {
    final a = todayFor(me!.id);
    if (a == null || a.clockOut != null) return;
    if (a.onBreak) a.breaks.last.end = DateTime.now();
    a.clockOut = DateTime.now();
    _save();
  }

  void startBreak() {
    final a = todayFor(me!.id);
    if (a == null || a.clockOut != null || a.onBreak) return;
    a.breaks.add(BreakEntry(DateTime.now()));
    _save();
  }

  void endBreak() {
    final a = todayFor(me!.id);
    if (a == null || !a.onBreak) return;
    a.breaks.last.end = DateTime.now();
    _save();
  }

  // ---- announcements & notifications (admin creates)
  void postAnnouncement(String title, String body, {bool push = true}) {
    announcements.insert(0, Announcement(id: _id(), title: title, body: body, createdAt: DateTime.now()));
    if (push) sendNotification('New announcement', title);
    _save();
  }

  void deleteAnnouncement(Announcement a) {
    announcements.remove(a);
    _save();
  }

  void sendNotification(String title, String body, {String? toUserId}) {
    final n = AppNotification(id: _id(), title: title, body: body, toUserId: toUserId, createdAt: DateTime.now());
    notifications.insert(0, n);
    onPush?.call(n);
    _save();
  }

  List<AppNotification> myNotifications() =>
      notifications.where((n) => n.toUserId == null || n.toUserId == me?.id).toList();

  int unreadCount() => myNotifications().where((n) => !n.readBy.contains(me!.id)).length;

  void markAllRead() {
    for (final n in myNotifications()) {
      if (!n.readBy.contains(me!.id)) n.readBy.add(me!.id);
    }
    _save();
  }
}
