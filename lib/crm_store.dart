import 'api/api_client.dart';
import 'api/api_config.dart';
import 'api/module_plug.dart';
import 'modules.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Rec = Map<String, dynamic>;

/// Local data for all CRM sections. Each section ("module") is a list of
/// records. When the web developer's APIs arrive, replace _load/_save per module.
class CrmStore extends ChangeNotifier {
  late SharedPreferences _p;
  final Map<String, List<Rec>> data = {};
  List<Rec> bin = [];
  List<Rec> logs = [];
  double monthlyTarget = 50000;
  bool maintenance = false;

  /// Dashboard layout the user arranged: section order, hidden sections, chart choices
  /// and the manual order of list screens. Kept on the phone, per user.
  static const dashSections = ['target', 'stats', 'people', 'conversion', 'floor', 'chart1', 'chart2', 'team', 'leaders', 'recent', 'announce'];
  List<String> dashOrder = [...dashSections];
  Set<String> dashHidden = {};
  Map<String, Map<String, dynamic>> charts = {
    'chart1': {'metric': 'revenue', 'kind': 'area', 'months': 6},
    'chart2': {'metric': 'deals', 'kind': 'bar', 'months': 6},
    'history': {'metric': 'revenue', 'kind': 'bar', 'months': 6},
  };
  Map<String, List<String>> manualOrder = {};

  void _saveLayout() => _p.setString('crm_layout', jsonEncode({'order': dashOrder, 'hidden': dashHidden.toList(), 'charts': charts, 'manual': manualOrder}));

  void _loadLayout() {
    final j = _p.getString('crm_layout');
    if (j == null) return;
    try {
      final m = Map<String, dynamic>.from(jsonDecode(j));
      final o = [for (final e in (m['order'] as List? ?? const [])) '$e'].where(dashSections.contains).toList();
      dashOrder = [...o, ...dashSections.where((e) => !o.contains(e))];
      dashHidden = {for (final e in (m['hidden'] as List? ?? const [])) '$e'};
      for (final e in (m['charts'] as Map? ?? const {}).entries) {
        charts['${e.key}'] = {...?charts['${e.key}'], ...Map<String, dynamic>.from(e.value)};
      }
      manualOrder = {for (final e in (m['manual'] as Map? ?? const {}).entries) '${e.key}': [for (final x in e.value as List) '$x']};
    } catch (_) {}
  }

  void setDashOrder(List<String> o) { dashOrder = o; _saveLayout(); notifyListeners(); }
  void toggleDash(String id) { dashHidden.contains(id) ? dashHidden.remove(id) : dashHidden.add(id); _saveLayout(); notifyListeners(); }
  void resetDash() {
    dashOrder = [...dashSections];
    dashHidden = {};
    charts = {'chart1': {'metric': 'revenue', 'kind': 'area', 'months': 6}, 'chart2': {'metric': 'deals', 'kind': 'bar', 'months': 6}, 'history': {'metric': 'revenue', 'kind': 'bar', 'months': 6}};
    _saveLayout();
    notifyListeners();
  }
  void setChart(String id, {String? metric, String? kind, int? months}) {
    final c = charts[id] ??= {};
    if (metric != null) c['metric'] = metric;
    if (kind != null) c['kind'] = kind;
    if (months != null) c['months'] = months;
    _saveLayout();
    notifyListeners();
  }

  /// Apply the order the user dragged this list into; new records go to the end.
  List<Rec> inManualOrder(String module, List<Rec> rows) {
    final o = manualOrder[module];
    if (o == null || o.isEmpty) return rows;
    final idx = {for (var i = 0; i < o.length; i++) o[i]: i};
    final sorted = [...rows]..sort((a, b) => (idx['${a['id']}'] ?? 1 << 30).compareTo(idx['${b['id']}'] ?? 1 << 30));
    return sorted;
  }
  void setManualOrder(String module, List<String> ids) { manualOrder[module] = ids; _saveLayout(); notifyListeners(); }

  static const modules = [
    'deals', 'leads', 'viewrec', 'team', 'email_templates', 'emails', 'training', 'moments',
    'shifts', 'holidays', 'departments', 'leave_types', 'leaves', 'kpis', 'jds', 'break_appeals',
    'tickets', 'transferred', 'categories', 'states', 'headlines', 'questions', 'chat', 'scores',
  ];

  /// HR attendance rules (CRM: HR Settings > Attendance Rules and Salary Rules).
  Map<String, dynamic> rules = {
    'shift_start': '10:00', 'grace_minutes': 15, 'required_minutes': 480, 'half_day_minutes': 240,
    'lates_per_deduction': 3, 'weekly_offs': [0], 'early_checkin_minutes': 60, 'early_off_minutes': 30,
    'free_signups_per_day': 5, 'break_minutes': 60, 'leave_approval_flow': 'Team Lead first, then HR',
    'leads_trend': 0, 'achieved_prospects': 0, 'live_update': '',
  };
  String notepad = '';
  bool largeText = false, reduceMotion = false, darkMode = false;
  /// Active floor call (Rush Hour etc.) shown as a banner to everyone.
  Map<String, dynamic>? floorCall;

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    List<Rec> read(String k) => (jsonDecode(_p.getString(k) ?? '[]') as List).map((e) => Map<String, dynamic>.from(e)).toList();
    for (final m in modules) {
      data[m] = read('crm_$m');
    }
    bin = read('crm_bin');
    logs = read('crm_logs');
    monthlyTarget = _p.getDouble('crm_target') ?? 50000;
    maintenance = _p.getBool('crm_maintenance') ?? false;
    _loadLayout();
    final rj = _p.getString('crm_rules');
    if (rj != null) rules = {...rules, ...Map<String, dynamic>.from(jsonDecode(rj))};
    notepad = _p.getString('crm_notepad') ?? '';
    largeText = _p.getBool('pref_large') ?? false;
    reduceMotion = _p.getBool('pref_motion') ?? false;
    darkMode = _p.getBool('pref_dark') ?? false;
    final fc = _p.getString('crm_floor');
    if (fc != null) floorCall = Map<String, dynamic>.from(jsonDecode(fc));
    if (!(_p.getBool('crm_v3') ?? false)) {
      for (final m in modules) {
        data[m] = [];
      }
      bin = [];
      logs = [];
      // Sample deals, leads and team members only in the demo build. The live app starts
      // empty so nothing invented can be mistaken for real CRM data.
      if (!ApiConfig.useApi) _seed();
      _seedHr();
      await _p.setBool('crm_v3', true);
      _save();
    }
    _dropLocalCopies(); // after the first-run seed, so connected lists start empty
  }

  String _id() => DateTime.now().microsecondsSinceEpoch.toString();
  String _ago(int days) => DateTime.now().subtract(Duration(days: days)).toIso8601String();

  void _seed() {
    Rec r(Map<String, dynamic> m, int days) => {...m, 'id': _id() + m.hashCode.toString(), 'createdAt': _ago(days)};
    data['team'] = [
      r({'name': 'Armghan', 'sudo_name': 'Daymon', 'employee_id_number': 'E-101', 'role': 'Closer', 'transfers': 12, 'goal': 12000, 'contract_type': 'Permanent'}, 1),
      r({'name': 'Raheem', 'sudo_name': 'Mason', 'employee_id_number': 'E-102', 'role': 'Closer', 'transfers': 9, 'goal': 10000, 'contract_type': 'Permanent'}, 2),
      r({'name': 'Ali Manzoor', 'sudo_name': 'Alex', 'employee_id_number': 'E-103', 'role': 'Sales Agent', 'transfers': 7, 'goal': 8000, 'contract_type': 'Probation'}, 3),
      r({'name': 'Ihtsham', 'sudo_name': 'Ethan', 'employee_id_number': 'E-104', 'role': 'Sales Agent', 'transfers': 6, 'goal': 8000, 'contract_type': 'Probation'}, 4),
      r({'name': 'Imaima', 'sudo_name': 'Imaima', 'employee_id_number': 'E-105', 'role': 'Sales Agent', 'transfers': 4, 'goal': 6000, 'contract_type': 'Permanent'}, 5),
    ];
    Rec d(String n, num v, num c, String by, String st, String cs, String owner, int days) =>
        r({'name': n, 'value': v, 'charge_payment': c, 'remaining_payment': v - c, 'closed_by': by, 'status': st, 'client_status': cs, 'business_owner_name': owner}, days);
    data['deals'] = [
      d('Bright Plumbing – Website', 2400, 1200, 'Armghan', 'WON', 'Active Customer', 'Tom Reed', 2),
      d('Apex Roofing – SEO', 1800, 900, 'Raheem', 'PENDING', 'Pending Sales', 'Dan Cole', 6),
      d('City HVAC – Ads', 3100, 3100, 'Armghan', 'WON', 'Dispatched Sales', 'Lisa Park', 12),
      d('Green Lawn Care', 950, 950, 'Ali Manzoor', 'WON', 'Active Customer', 'Sam Ortiz', 35),
      d('Metro Electric', 2700, 1350, 'Ihtsham', 'WON', 'On Hold', 'Kyle Brooks', 41),
      d('Summit Painting', 1500, 1500, 'Raheem', 'WON', 'Case Study', 'Amy Ross', 70),
      d('Lakeside Movers', 2200, 2200, 'Imaima', 'WON', 'Win Back', 'Joe Hill', 95),
      d('Oak Garage Doors', 800, 0, 'Ali Manzoor', 'DRAFT', 'Pending Sales', 'Ben Oak', 1),
    ];
    data['leads'] = [
      r({'name': 'Mark Davis', 'business_name': 'Davis Plumbing', 'phone': '(555) 010-2211', 'trade': 'Plumbing', 'state': 'Texas', 'city': 'Austin', 'source': 'Cold call', 'status': 'No Answer', 'notes': ''}, 0),
      r({'name': 'Rita Gomez', 'business_name': 'Gomez Roofing', 'phone': '(555) 010-4432', 'trade': 'Roofing', 'state': 'Florida', 'city': 'Tampa', 'source': 'Cold call', 'status': 'Callback Scheduled', 'notes': 'Call back Friday'}, 1),
      r({'name': 'Paul Wen', 'business_name': 'Wen HVAC', 'phone': '(555) 010-8890', 'trade': 'HVAC', 'state': 'Ohio', 'city': 'Dayton', 'source': 'Referral', 'status': 'Interested', 'notes': 'Wants a quote'}, 2),
      r({'name': 'Nina Shah', 'business_name': 'Shah Landscaping', 'phone': '(555) 010-1177', 'trade': 'Landscaping', 'state': 'Arizona', 'city': 'Mesa', 'source': 'List A', 'status': 'Not Interested', 'notes': ''}, 3),
    ];
    data['viewrec'] = [
      r({'name': 'Carl Young', 'business_name': 'Young Garage Doors', 'phone': '(555) 020-3344', 'email': 'carl@example.com', 'trade': 'Garage Doors', 'state': 'Nevada', 'city': 'Reno', 'status': 'New', 'created_by': 'Demo Employee'}, 0),
      r({'name': 'Beth Lane', 'business_name': 'Lane Cleaning', 'phone': '(555) 020-9911', 'email': 'beth@example.com', 'trade': 'Cleaning', 'state': 'Georgia', 'city': 'Atlanta', 'status': 'Verified', 'created_by': 'Demo Closer'}, 1),
    ];
    data['email_templates'] = [
      r({'name': 'Website proposal', 'subject': 'Your website proposal', 'body_html': 'Hi {{name}}, thanks for your time today. Attached is the proposal we discussed.'}, 10),
    ];
    data['training'] = [
      r({'kind': 'Written', 'title': 'Opening a call', 'body': 'Greet, confirm the business name, ask one open question before pitching.', 'department': 'Everybody', 'is_pinned': 'Yes'}, 20),
    ];
    data['moments'] = [
      r({'name': 'Rush Hour', 'minutes': 60, 'message': 'ALL HANDS ON DECK', 'tone': 'Energetic', 'is_active': 'Yes'}, 30),
      r({'name': 'Break Time', 'minutes': 15, 'message': 'BREAK TIME — BACK SOON', 'tone': 'Calm', 'is_active': 'Yes'}, 30),
      r({'name': 'Prayer Time', 'minutes': 20, 'message': 'PRAYER TIME', 'tone': 'Calm', 'is_active': 'Yes'}, 30),
      r({'name': 'Lunch', 'minutes': 45, 'message': 'LUNCH BREAK', 'tone': 'Calm', 'is_active': 'Yes'}, 30),
    ];
    data['emails'] = [];
  }

  void _seedHr() {
    Rec r(Map<String, dynamic> m) => {...m, 'id': _id() + m.hashCode.toString(), 'createdAt': DateTime.now().toIso8601String()};
    data['departments'] = [r({'name': 'Sales'}), r({'name': 'Support'}), r({'name': 'HR'}), r({'name': 'Management'})];
    data['shifts'] = [r({'name': 'Day shift', 'start_time': '10:00', 'end_time': '19:00', 'grace_minutes': 15, 'break_minutes': 60})];
    data['holidays'] = [r({'name': 'Pakistan Day', 'start_date': '2027-03-23', 'end_date': '2027-03-23'})];
    data['leave_types'] = [
      r({'name': 'Annual Leave', 'code': 'AL', 'annual_quota': 14, 'monthly_quota': 0, 'paid': 'Paid'}),
      r({'name': 'Casual Leave', 'code': 'CL', 'annual_quota': 10, 'monthly_quota': 1, 'paid': 'Paid'}),
      r({'name': 'Sick Leave', 'code': 'SL', 'annual_quota': 8, 'monthly_quota': 0, 'paid': 'Paid'}),
      r({'name': 'Unpaid Leave', 'code': 'UL', 'annual_quota': 0, 'monthly_quota': 0, 'paid': 'Unpaid'}),
    ];
    data['categories'] = [for (final t in ['Plumbing', 'Roofing', 'HVAC', 'Landscaping', 'Electric', 'Cleaning', 'Garage Doors', 'Painting']) r({'name': t})];
    data['states'] = [for (final t in ['Texas', 'Florida', 'Ohio', 'Arizona', 'Nevada', 'Georgia']) r({'name': t})];
    data['headlines'] = [r({'name': 'Welcome to the floor', 'message': 'Hit your goals today.'})];
    for (final m in ['shifts', 'holidays', 'departments', 'leave_types', 'categories', 'states', 'headlines']) {
      _p.setString('crm_$m', jsonEncode(data[m]));
    }
  }

  void touch() => _save();

  /// Game scores. Stored on this phone until the API shares them across the team.
  void addScore(String game, String user, int score, int level) {
    list('scores').add({'id': _id(), 'game': game, 'user': user, 'score': score, 'level': level, 'createdAt': DateTime.now().toIso8601String()});
    _save();
  }

  void setPref({bool? large, bool? motion, bool? dark}) {
    if (dark != null) { darkMode = dark; _p.setBool('pref_dark', dark); }
    if (large != null) { largeText = large; _p.setBool('pref_large', large); }
    if (motion != null) { reduceMotion = motion; _p.setBool('pref_motion', motion); }
    notifyListeners();
  }

  void sendChat(String channel, String from, String text) {
    list('chat').add({'id': _id(), 'channel': channel, 'from': from, 'text': text, 'createdAt': DateTime.now().toIso8601String()});
    _save();
  }

  void setRule(String k, dynamic v) {
    rules[k] = v;
    _save();
  }

  void saveNotepad(String t) {
    notepad = t;
    _save();
  }

  void callFloor(Rec? call) {
    floorCall = call;
    _save();
  }

  void _save() {
    for (final m in modules) {
      _p.setString('crm_$m', jsonEncode(data[m]));
    }
    _p.setString('crm_bin', jsonEncode(bin));
    _p.setString('crm_logs', jsonEncode(logs));
    _p.setDouble('crm_target', monthlyTarget);
    _p.setString('crm_rules', jsonEncode(rules));
    _p.setString('crm_notepad', notepad);
    floorCall == null ? _p.remove('crm_floor') : _p.setString('crm_floor', jsonEncode(floorCall));
    notifyListeners();
  }

  // ---- server sync (see api/module_plug.dart). Modules not listed there stay on this phone.
  ApiClient? client;
  void Function(String message)? onError;
  final Set<String> loading = {};
  final Map<String, DateTime> pulledAt = {};

  bool isLive(String m) => ApiConfig.useApi && client != null && ModulePlug.isLive(m);
  bool readOnly(String m) => isLive(m) && ModulePlug.isReadOnly(m);

  /// May this action ('add', 'edit', 'delete', 'decide') be done on this list?
  bool can(String m, String action) => !isLive(m) || ModulePlug.endpoints[m]!.writes.contains(action);

  /// Why a connected list is empty (usually: this account may not open it).
  final Map<String, String> denied = {};

  /// The website's own dashboard figures, when this account may see them.
  Map<String, dynamic> serverStats = {};

  static const _viewOnly = 'This cannot be done in the app yet: please use the website.';

  /// Connected lists must only ever show server data. Anything already on the phone
  /// (including sample records from old builds) is set aside once, not destroyed.
  void _dropLocalCopies() {
    if (!ApiConfig.useApi) return;
    for (final m in ModulePlug.live) {
      if (_p.getBool('crm_server_$m') ?? false) continue;
      final old = _p.getString('crm_$m');
      if (old != null) _p.setString('crm_backup_$m', old);
      data[m] = [];
      _p.setString('crm_$m', '[]');
      _p.setBool('crm_server_$m', true);
    }
  }

  /// Signing out removes what was downloaded, so the next account cannot see it.
  void clearServerData() {
    if (!ApiConfig.useApi) return;
    for (final m in ModulePlug.live) {
      data[m] = [];
    }
    serverStats = {};
    logs = [];
    maintenance = false;
    denied.clear();
    pulledAt.clear();
    _save();
  }

  Future<void> pullDashboard() async {
    if (!ApiConfig.useApi || client == null) return;
    try {
      final r = await client!.get('/web/admin');
      final s = r is Map && r['data'] is Map ? (r['data'] as Map)['stats'] : null;
      if (s is! Map) return;
      serverStats = Map<String, dynamic>.from(s);
      final t = num.tryParse('${s['monthly_target']}');
      if (t != null && t > 0) monthlyTarget = t.toDouble();
      notifyListeners();
    } on ApiException catch (e) {
      if (e.status == 403) serverStats = {};
    }
  }

  double? _stat(String k) => num.tryParse('${serverStats[k]}')?.toDouble();

  /// Download a module from the server and replace the local copy. Keeps the saved copy if it fails.
  Future<void> pull(String m, {bool quiet = true}) async {
    if (!isLive(m) || loading.contains(m)) return;
    final cfg = Modules.byId(m), api = ModulePlug.endpoints[m];
    if (cfg == null || api == null) return;
    loading.add(m);
    notifyListeners();
    try {
      data[m] = await ModuleCodec.fetchAll(client!, cfg, api);
      denied.remove(m);
      pulledAt[m] = DateTime.now();
      _save();
    } on ApiException catch (e) {
      if (e.status == 403) {
        data[m] = [];
        denied[m] = e.message;
        pulledAt[m] = DateTime.now();
        _save();
      } else if (!quiet && !e.unauthorized) {
        onError?.call(e.message);
      }
    } catch (_) {
      // an unexpected response shape must never break the screen: keep what we have
    } finally {
      loading.remove(m);
      notifyListeners();
    }
  }

  /// Refresh every module that is switched on. Called after each app refresh.
  Future<void> pullAllLive() async {
    for (final m in ModulePlug.live.where(ModulePlug.background.contains)) {
      final at = pulledAt[m];
      if (at == null || DateTime.now().difference(at).inMinutes >= 3) await pull(m);
    }
    await pullDashboard();
    await pullSystem();
  }

  /// System log and the maintenance switch, when this account may see them.
  Future<void> pullSystem() async {
    if (!ApiConfig.useApi || client == null) return;
    try {
      final r = await client!.get('/web/admin/global-settings');
      final d = r is Map ? r['data'] : null;
      if (d is Map && d['is_maintenance'] is bool) maintenance = d['is_maintenance'] as bool;
    } on ApiException {/* owner only */}
    try {
      final r = await client!.get('/web/admin/logs');
      final d = r is Map && r['data'] is Map ? (r['data'] as Map)['logs'] : null;
      final rows = d is Map && d['data'] is List ? d['data'] as List : null;
      if (rows != null) {
        logs = [
          for (final l in rows)
            if (l is Map)
              <String, dynamic>{
                'at': '${l['created_at']}',
                'user': l['user'] is Map ? '${l['user']['name']}' : 'System',
                'action': '${l['action_type'] ?? ''}',
                'desc': '${l['description'] ?? ''}',
              },
        ];
      }
    } on ApiException {/* not allowed to read the log */}
    notifyListeners();
  }

  /// The record as the website wants it: chosen names become their numbers.
  Map<String, dynamic> _payload(String m, Rec rec) {
    final cfg = Modules.byId(m)!, api = ModulePlug.endpoints[m]!;
    final body = ModuleCodec.toServer(cfg, api, rec);
    for (final e in api.ids.entries) {
      final (lookup, serverKey) = e.value;
      final name = '${rec[e.key] ?? ''}';
      body.remove(api.rename[e.key] ?? e.key);
      for (final r in list(lookup)) {
        if (name.isNotEmpty && r['name'] == name) body[serverKey] = int.tryParse('${r['id']}') ?? r['id'];
      }
    }
    return body;
  }

  /// Send one change, then reload the list so the screen shows exactly what the website holds.
  Future<void> _send(String m, Future<dynamic> Function(String to) call) async {
    final api = ModulePlug.endpoints[m]!;
    try {
      final r = await call('/${api.writePath}');
      final said = r is Map ? '${r['message'] ?? ''}' : '';
      onError?.call(said.isEmpty ? 'Saved on the website' : said);
    } on ApiException catch (e) {
      onError?.call(e.network ? 'Not saved: ${e.message}' : e.message);
    }
    await pull(m);
  }

  List<Rec> list(String m) => data[m] ??= [];

  void log(String user, String action, String desc) {
    logs.insert(0, {'at': DateTime.now().toIso8601String(), 'user': user, 'action': action, 'desc': desc});
    if (logs.length > 300) logs.removeLast();
  }

  void add(String m, Rec rec, {String user = 'Admin'}) {
    if (!can(m, 'add')) {
      onError?.call(_viewOnly);
      return;
    }
    if (isLive(m)) {
      _send(m, (to) => client!.post(to, _payload(m, rec)));
      return;
    }
    rec['id'] = _id();
    rec['createdAt'] = DateTime.now().toIso8601String();
    rec['created_by'] ??= user;
    list(m).insert(0, rec);
    log(user, 'Created', '$m: ${rec['name'] ?? rec['title'] ?? rec['subject'] ?? ''}');
    _save();
  }

  void update(String m, Rec rec, {String user = 'Admin'}) {
    if (isLive(m)) {
      final status = '${rec['status'] ?? ''}'.toLowerCase();
      if (can(m, 'decide') && (status == 'approved' || status == 'rejected')) {
        _send(m, (to) => client!.post('$to/${rec['id']}/decide', {'status': status}));
      } else if (m == 'tickets' && can(m, 'edit')) {
        _send(m, (to) => client!.put('$to/${rec['id']}/status', _payload(m, rec)));
      } else if (can(m, 'edit')) {
        _send(m, (to) => client!.put('$to/${rec['id']}', _payload(m, rec)));
      } else {
        onError?.call(_viewOnly);
        pull(m); // put back what the server has
      }
      return;
    }
    log(user, 'Updated', '$m: ${rec['name'] ?? rec['title'] ?? rec['subject'] ?? ''}');
    _save();
  }

  void remove(String m, Rec rec, {String user = 'Admin'}) {
    if (!can(m, 'delete')) {
      onError?.call(_viewOnly);
      return;
    }
    list(m).remove(rec);
    if (isLive(m)) {
      // the website decides what goes to its own recycle bin
      _send(m, (to) => client!.delete('$to/${rec['id']}'));
      return;
    }
    bin.insert(0, {'module': m, 'deletedAt': DateTime.now().toIso8601String(), 'rec': rec});
    log(user, 'Deleted', '$m: ${rec['name'] ?? rec['title'] ?? rec['subject'] ?? ''}');
    _save();
  }

  void restore(Rec entry) {
    if (isLive('${entry['module']}')) {
      onError?.call(_viewOnly);
      return;
    }
    bin.remove(entry);
    list(entry['module']).insert(0, Map<String, dynamic>.from(entry['rec']));
    log('Admin', 'Restored', '${entry['module']}');
    _save();
  }

  int get pendingAppeals => list('break_appeals').where((r) => r['status'] == 'Pending').length;

  void setMaintenance(bool v) {
    if (ApiConfig.useApi && client != null) {
      onError?.call(_viewOnly);
      return;
    }
    maintenance = v;
    _p.setBool('crm_maintenance', v);
    notifyListeners();
  }

  void setTarget(double v) {
    monthlyTarget = v;
    _save();
  }

  // ---- derived numbers for dashboard / reports
  num _n(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;
  bool _counts(Rec d) => d['status'] == 'WON' && d['client_status'] != 'Charge Back' && d['client_status'] != 'Deactivated';

  List<Rec> get deals => list('deals');
  double get revenue => _stat('total_revenue') ?? deals.where(_counts).fold(0.0, (a, d) => a + _n(d['value']));
  int get dealsClosed => _stat('deals_closed')?.round() ?? deals.where(_counts).length;
  double get avgDeal => _stat('avg_deal_size') ?? (dealsClosed == 0 ? 0 : revenue / dealsClosed);

  DateTime _date(Rec r) => DateTime.tryParse('${r['createdAt']}') ?? DateTime.now();

  double revenueInMonth(DateTime m) =>
      deals.where((d) => _counts(d) && _date(d).year == m.year && _date(d).month == m.month).fold(0.0, (a, d) => a + _n(d['value']));
  int dealsInMonth(DateTime m) => deals.where((d) => _counts(d) && _date(d).year == m.year && _date(d).month == m.month).length;

  /// Conversion = deals closed / lead transfers (from team records).
  double get conversion {
    final server = _stat('conversion_rate');
    if (server != null) return server.clamp(0, 100).toDouble();
    final t = list('team').fold<num>(0, (a, m) => a + _n(m['transfers']));
    return t == 0 ? 0 : (dealsClosed / t * 100).clamp(0, 100).toDouble();
  }

  /// Leaderboard rows: name, revenue, deals, goal, transfers.
  List<Map<String, dynamic>> leaderboard({DateTime? month}) {
    final rows = <Map<String, dynamic>>[];
    for (final m in list('team')) {
      final mine = deals.where((d) => _counts(d) && d['closed_by'] == m['name'] && (month == null || (_date(d).year == month.year && _date(d).month == month.month)));
      final rev = mine.fold(0.0, (a, d) => a + _n(d['value']));
      final tr = _n(m['transfers']);
      rows.add({'name': m['name'], 'role': m['role'], 'revenue': rev, 'deals': mine.length, 'goal': _n(m['goal']), 'transfers': tr, 'conv': tr == 0 ? 0.0 : (mine.length / tr * 100).clamp(0, 100)});
    }
    rows.sort((a, b) => (b['revenue'] as double).compareTo(a['revenue'] as double));
    return rows;
  }
}
