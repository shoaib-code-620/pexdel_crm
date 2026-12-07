class AppUser {
  String id, name, email, password, role; // role = key from access.dart
  String username, designation, department, contact, joining, employment, disableMessage, performer;
  double salary;
  bool active;
  bool strict; // permissions come from the server: use exactly those, no role shortcuts
  String roleLabel; // e.g. "Web Developer" (a custom role stored as agent)
  List<String> perms;
  AppUser({
    required this.id, required this.name, required this.email, required this.password, required this.role,
    this.salary = 0, this.active = true, this.username = '', this.designation = '', this.department = '',
    this.contact = '', this.joining = '', this.employment = 'Probation', this.disableMessage = '', this.performer = '', this.strict = false, this.roleLabel = '',
    List<String>? perms,
  }) : perms = perms ?? [];
  bool get isOwner => role == 'superadmin';
  bool get isAdmin => role == 'superadmin' || role == 'admin';
  static const ownerOnly = ['companies', 'system_logs', 'global_settings'];
  bool can(String p) => isOwner || (!strict && role == 'admin' && !ownerOnly.contains(p)) || perms.contains(p);
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'email': email, 'password': password, 'role': role, 'salary': salary, 'active': active,
        'username': username, 'designation': designation, 'department': department, 'contact': contact, 'joining': joining,
        'employment': employment, 'disableMessage': disableMessage, 'performer': performer, 'perms': perms,
        'strict': strict, 'roleLabel': roleLabel,
      };
  factory AppUser.fromJson(Map<String, dynamic> j) {
    var role = '${j['role']}';
    if (role == 'employee') role = 'agent';
    if (role == 'admin' && j['perms'] == null) role = 'superadmin';
    return AppUser(
      id: j['id'], name: j['name'], email: j['email'], password: j['password'], role: role,
      salary: (j['salary'] as num).toDouble(), active: j['active'] ?? true,
      username: j['username'] ?? '', designation: j['designation'] ?? '', department: j['department'] ?? '',
      contact: j['contact'] ?? '', joining: j['joining'] ?? '', employment: j['employment'] ?? 'Probation',
      disableMessage: j['disableMessage'] ?? '', performer: j['performer'] ?? '',
      perms: List<String>.from(j['perms'] ?? <String>[]),
      strict: j['strict'] ?? false, roleLabel: j['roleLabel'] ?? '',
    );
  }
}

class BreakEntry {
  DateTime start;
  DateTime? end;
  String type; // short_1, half_1 ... (server) or '' (local)
  BreakEntry(this.start, [this.end, this.type = '']);
  String get label => breakLabel(type);
  Duration get duration => (end ?? DateTime.now()).difference(start);
  Map<String, dynamic> toJson() => {'s': start.toIso8601String(), 'e': end?.toIso8601String(), 't': type};
  factory BreakEntry.fromJson(Map<String, dynamic> j) => BreakEntry(DateTime.parse(j['s']), j['e'] == null ? null : DateTime.parse(j['e']), j['t'] ?? '');
}

class Attendance {
  String id, userId, date; // date yyyy-MM-dd
  DateTime clockIn;
  DateTime? clockOut;
  List<BreakEntry> breaks;
  String userName; // filled by the server on staff-wide lists
  Attendance({required this.id, required this.userId, required this.date, required this.clockIn, this.clockOut, List<BreakEntry>? breaks, this.userName = ''}) : breaks = breaks ?? [];
  bool get onBreak => breaks.isNotEmpty && breaks.last.end == null;
  Duration get breakTime => breaks.fold(Duration.zero, (a, b) => a + b.duration);
  Duration get workedTime => (clockOut ?? DateTime.now()).difference(clockIn) - breakTime;
  Map<String, dynamic> toJson() => {'id': id, 'userId': userId, 'date': date, 'in': clockIn.toIso8601String(), 'out': clockOut?.toIso8601String(), 'breaks': breaks.map((b) => b.toJson()).toList(), 'un': userName};
  factory Attendance.fromJson(Map<String, dynamic> j) => Attendance(
        id: j['id'], userId: j['userId'], date: j['date'], clockIn: DateTime.parse(j['in']),
        clockOut: j['out'] == null ? null : DateTime.parse(j['out']),
        breaks: (j['breaks'] as List).map((b) => BreakEntry.fromJson(b)).toList(), userName: j['un'] ?? '');
}

class Announcement {
  String id, title, body;
  DateTime createdAt;
  Announcement({required this.id, required this.title, required this.body, required this.createdAt});
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'body': body, 'at': createdAt.toIso8601String()};
  factory Announcement.fromJson(Map<String, dynamic> j) => Announcement(id: j['id'], title: j['title'], body: j['body'], createdAt: DateTime.parse(j['at']));
}

class AppNotification {
  String id, title, body;
  String? toUserId; // null = everyone
  DateTime createdAt;
  List<String> readBy;
  AppNotification({required this.id, required this.title, required this.body, this.toUserId, required this.createdAt, List<String>? readBy}) : readBy = readBy ?? [];
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'body': body, 'to': toUserId, 'at': createdAt.toIso8601String(), 'read': readBy};
  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(id: j['id'], title: j['title'], body: j['body'], toUserId: j['to'], createdAt: DateTime.parse(j['at']), readBy: List<String>.from(j['read']));
}

String breakLabel(String t) {
  final m = RegExp(r'^(short|half)_(\d)$').firstMatch(t);
  if (m == null) return 'Break';
  return '${m.group(1) == 'short' ? 'Short break' : 'Half break'} ${m.group(2)}';
}

/// What the server says about today: clock-in window, shift and which breaks can be taken next.
class BreakOption {
  final String type;
  final bool needsApproval;
  final String? approval; // none, pending, approved ...
  BreakOption(this.type, this.needsApproval, this.approval);
}

class TodayInfo {
  final String state; // not_clocked_in, clocked_in, on_break, clocked_out ...
  final bool windowOpen;
  final String windowMessage;
  final DateTime? opensAt, closesAt, autoClockOutAt;
  final String shiftName;
  final bool breaksAllowed;
  final List<BreakOption> options;
  TodayInfo({this.state = '', this.windowOpen = true, this.windowMessage = '', this.opensAt, this.closesAt, this.autoClockOutAt, this.shiftName = '', this.breaksAllowed = true, this.options = const []});
}
