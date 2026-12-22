import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'access.dart';
import 'api/api_client.dart';
import 'api/api_config.dart';
import 'api/api_service.dart';
import 'models.dart';
import 'payroll.dart';
import 'reminders.dart';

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

  // ---- backend (only used when built with --dart-define=USE_API=true)
  bool get remote => ApiConfig.useApi;
  ApiClient? _client;
  ApiClient? get client => _client;
  ApiService? api;
  List<Map<String, dynamic>> _queue = []; // attendance actions made offline, sent when back online
  bool syncing = false;
  /// Section the shell should open next (set when a push notification is tapped).
  String? openRequest;
  void requestOpen(String section) {
    openRequest = section;
    notifyListeners();
  }
  /// Runs after each successful refresh (used to pull server-connected CRM modules).
  Future<void> Function()? afterRefresh;
  bool offline = false; // last attempt could not reach the server
  int get pending => _queue.length;
  TodayInfo? today; // clock-in window, shift and break options from the server
  DateTime? lastSync;

  /// Shows a message to the user (set by main.dart).
  void Function(String message)? onError;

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
    if (remote) {
      _client = ApiClient();
      await _client!.loadToken();
      api = ApiService(_client!);
      _client!.onUnauthorized = () {
        if (me != null) {
          logout(callApi: false);
          onError?.call('Your session expired. Please sign in again.');
        }
      };
      _queue = (jsonDecode(_p.getString('queue') ?? '[]') as List).map((e) => Map<String, dynamic>.from(e)).toList();
    }
    // demo accounts left over from an earlier demo build have no place in the live app
    if (remote) users.removeWhere((u) => RegExp(r'^u[1-5]$').hasMatch(u.id) && u.email.endsWith('@sis.com'));
    if (users.isEmpty && !remote) {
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
    if (remote && !(_client?.hasToken ?? false)) me = null;
    notifyListeners();
    if (remote && me != null) refresh();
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
  Future<String?> login(String email, String pw) async {
    if (remote) {
      try {
        final u = await api!.login(email.trim(), pw);
        users.removeWhere((x) => x.id == u.id);
        users.add(u);
        me = u;
        _p.setString('me', u.id);
        _save();
        await refresh();
        return null;
      } on ApiException catch (e) {
        return e.message;
      }
    }
    final u = users.where((u) => u.email.toLowerCase() == email.trim().toLowerCase() && u.password == pw).firstOrNull;
    if (u == null) return 'Wrong email or password';
    if (!u.active) return u.disableMessage.isNotEmpty ? u.disableMessage : 'This account is deactivated';
    me = u;
    _p.setString('me', u.id);
    notifyListeners();
    return null;
  }

  /// Returns an error message, or null when the password was changed.
  Future<String?> changePassword(String current, String next) async {
    if (next.length < (remote ? 8 : 6)) return 'Use at least ${remote ? 8 : 6} characters';
    if (remote) {
      try {
        await api!.changePassword(current, next);
        return null;
      } on ApiException catch (e) {
        return e.message;
      }
    }
    if (me!.password != current) return 'Current password is wrong';
    me!.password = next;
    _save();
    return null;
  }

  void logout({bool callApi = true}) {
    if (remote && callApi) api?.logout().catchError((_) {});
    me = null;
    _p.remove('me');
    notifyListeners();
  }

  // ---- server salary summaries (cached per user and month)
  final Map<String, PayStat> summaries = {};
  final Set<String> _summaryAsked = {};

  /// Fetch the server's salary summary once per user/month; local rules show until it lands.
  void ensureSummary(String userId, String month, {bool force = false}) {
    final key = '$userId|$month';
    if (!remote || api == null || (!force && _summaryAsked.contains(key))) return;
    _summaryAsked.add(key);
    Future(() async {
      try {
        final j = await api!.summary(month, userId: userId == me?.id ? null : userId);
        if (j != null) {
          summaries[key] = PayStat.fromServer(j);
          notifyListeners();
        }
      } on ApiException {
        // not allowed or not available: keep the local estimate
      }
    });
  }

  // ---- sync with the backend
  /// Pull the latest attendance, announcements and notifications. Safe to call often.
  Future<void> refresh({bool quiet = true}) async {
    if (!remote || me == null || syncing) return;
    syncing = true;
    try {
      await _flushQueue();
      final today = dayKey(DateTime.now());
      final from = dayKey(DateTime.now().subtract(const Duration(days: 62)));
      final mine = await api!.attendance(from: from, to: today);
      attendance.removeWhere((a) => a.userId == me!.id);
      attendance.addAll(mine);
      if (!me!.isOwner) {
        try {
          this.today = await api!.today();
        } on ApiException catch (e) {
          if (e.unauthorized) rethrow;
        }
      }
      if (me!.can('attendance')) {
        try {
          final all = await api!.attendance(from: today, to: today, all: true);
          attendance.removeWhere((a) => a.userId != me!.id);
          for (final a in all.where((a) => a.userId != me!.id)) {
            attendance.add(a);
            if (a.userName.isNotEmpty && !users.any((u) => u.id == a.userId)) {
              users.add(AppUser(id: a.userId, name: a.userName, email: '', password: '', role: 'agent', strict: true));
            }
          }
        } on ApiException catch (e) {
          if (e.unauthorized) rethrow;
        }
      }
      // each part stands alone: one odd answer must not stop the ones after it
      try {
        announcements = await api!.announcements();
      } on FormatException {/* keep the saved copy */}
      try {
        final mineRead = me!.id;
        notifications = (await api!.notifications()).map((n) {
          if (n.readBy.isNotEmpty) n.readBy = [mineRead];
          return n;
        }).toList();
      } on FormatException {/* keep the saved copy */}
      if (me!.can('users')) {
        try {
          final list = await api!.users();
          users = [...list.where((u) => u.id != me!.id), me!];
        } on ApiException {/* not allowed to list users */}
      }
      lastSync = DateTime.now();
      if (offline) {
        offline = false;
        notifyListeners();
      }
      afterRefresh?.call();
      _save();
    } on ApiException catch (e) {
      if (e.network && !offline) {
        offline = true;
        notifyListeners();
      }
      if (!quiet && !e.unauthorized) onError?.call(e.message);
    } finally {
      syncing = false;
    }
  }

  void _saveQueue() => _p.setString('queue', jsonEncode(_queue));

  Future<void> _flushQueue() async {
    while (_queue.isNotEmpty) {
      final q = _queue.first;
      final at = DateTime.parse(q['at']);
      try {
        switch (q['type']) {
          case 'clock_in': await api!.clockIn(at);
          case 'clock_out': await api!.clockOut(at);
          case 'break_start': await api!.startBreak('${q['btype'] ?? 'half_1'}', at);
          case 'break_end': await api!.endBreak(at);
        }
      } on ApiException catch (e) {
        if (e.network) return; // still offline, keep it for later
        // the server refused it (for example already clocked in): drop it
      }
      _queue.removeAt(0);
      _saveQueue();
    }
  }

  /// Apply an attendance action on the phone straight away, then confirm it with the server.
  /// If there is no connection it is kept and sent later with the time it really happened.
  Future<void> _act(String type, void Function() local, Future<void> Function(DateTime at) call, {Map<String, dynamic>? extra}) async {
    local();
    _save();
    if (!remote) return;
    final at = DateTime.now();
    try {
      await _flushQueue();
      await call(at);
    } on ApiException catch (e) {
      if (e.network) {
        _queue.add({'type': type, 'at': at.toIso8601String(), ...?extra});
        _saveQueue();
        onError?.call('No connection. Saved on this phone and it will be sent when you are online.');
        return;
      }
      onError?.call(e.message);
    }
    syncing = false;
    await refresh();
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

  Future<void> clockIn() async {
    if (me == null || todayFor(me!.id) != null) return;
    await _act('clock_in', () => attendance.add(Attendance(id: _id(), userId: me!.id, date: dayKey(DateTime.now()), clockIn: DateTime.now())), (at) => api!.clockIn(remote ? null : at));
  }

  Future<void> clockOut() async {
    final a = todayFor(me!.id);
    if (a == null || a.clockOut != null) return;
    await _act('clock_out', () {
      if (a.onBreak) a.breaks.last.end = DateTime.now();
      a.clockOut = DateTime.now();
    }, (at) => api!.clockOut());
    if (remindersOn) Reminders.cancelBreakOver().catchError((_) {});
  }

  // ---- local reminders (set from main.dart so the store can read the HR rules)
  int Function() breakLimit = () => 60;
  String Function() shiftStart = () => '10:00';
  bool get appLock => _p.getBool('pref_lock') ?? false;
  Future<void> setAppLock(bool on) async {
    await _p.setBool('pref_lock', on);
    notifyListeners();
  }

  bool get remindersOn => _p.getBool('pref_remind') ?? false;

  /// Returns false when notification permission was refused.
  Future<bool> setReminders(bool on) async {
    if (on) {
      if (!await Reminders.allow()) return false;
      await Reminders.scheduleClockIn(shiftStart());
    } else {
      await Reminders.cancelClockIn();
      await Reminders.cancelBreakOver();
    }
    await _p.setBool('pref_remind', on);
    notifyListeners();
    return true;
  }

  /// [type] is short_1 / half_1 ... (required by the server, ignored for local-only use).
  Future<void> startBreak({String type = 'half_1'}) async {
    final a = todayFor(me!.id);
    if (a == null || a.clockOut != null || a.onBreak) return;
    await _act('break_start', () => a.breaks.add(BreakEntry(DateTime.now(), null, remote ? type : '')), (at) => api!.startBreak(type, remote ? null : at), extra: {'btype': type});
    if (remindersOn) Reminders.scheduleBreakOver(breakLimit()).catchError((_) {});
  }

  /// Ask a manager to approve a short break. Returns an error message or null.
  Future<String?> requestBreakApproval(String type) async {
    if (!remote) return null;
    try {
      await api!.breakAppeal(type);
      await refresh();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<void> endBreak() async {
    final a = todayFor(me!.id);
    if (a == null || !a.onBreak) return;
    await _act('break_end', () => a.breaks.last.end = DateTime.now(), (at) => api!.endBreak());
    if (remindersOn) Reminders.cancelBreakOver().catchError((_) {});
  }

  // ---- announcements & notifications (admin creates)
  Future<void> _call(Future<void> Function() f) async {
    try {
      await f();
      syncing = false;
      await refresh(quiet: false);
    } on ApiException catch (e) {
      onError?.call(e.message);
    }
  }

  void postAnnouncement(String title, String body, {bool push = true}) {
    if (remote) {
      _call(() => api!.postAnnouncement(title, body));
      return;
    }
    announcements.insert(0, Announcement(id: _id(), title: title, body: body, createdAt: DateTime.now()));
    if (push) sendNotification('New announcement', title);
    _save();
  }

  void deleteAnnouncement(Announcement a) {
    if (remote) {
      _call(() => api!.deleteAnnouncement(a.id));
      return;
    }
    announcements.remove(a);
    _save();
  }

  void sendNotification(String title, String body, {String? toUserId}) {
    if (remote) {
      _call(() => api!.sendNotification(title, body, toUserId: toUserId));
      return;
    }
    final n = AppNotification(id: _id(), title: title, body: body, toUserId: toUserId, createdAt: DateTime.now());
    notifications.insert(0, n);
    onPush?.call(n);
    _save();
  }

  List<AppNotification> myNotifications() =>
      notifications.where((n) => n.toUserId == null || n.toUserId == me?.id).toList();

  int unreadCount() => myNotifications().where((n) => !n.readBy.contains(me!.id)).length;

  void markAllRead() {
    if (remote) api!.markAllRead().then((_) => refresh()).catchError((_) {});
    for (final n in myNotifications()) {
      if (!n.readBy.contains(me!.id)) n.readBy.add(me!.id);
    }
    _save();
  }
}
