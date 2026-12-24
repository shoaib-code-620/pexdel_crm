import '../crm_store.dart' show Rec;
import '../modules.dart';
import 'api_client.dart';

/// ─────────────────────────────────────────────────────────────────────────────
///  THE PLUG TABLE: the only place to edit when the developer's APIs arrive.
///
///  1. Check the path and field names against his openapi.yaml.
///  2. If a field has a different name, add it to `rename` (app key -> server key).
///  3. Add the module id to [ModulePlug.live]. Done: its screens now read and write the server,
///     the LOCAL tag disappears, and nothing else in the app has to change.
///
///  A module that is not in [live] keeps using the data stored on the phone.
/// ─────────────────────────────────────────────────────────────────────────────
class ModuleApi {
  final String path;

  /// app field -> server field, only for names that differ.
  final Map<String, String> rename;

  /// Extra list filters, e.g. {'type': 'client'}.
  final Map<String, String> query;

  /// Last-chance adjustments when something special is needed.
  final Rec Function(Rec appRecord)? readHook;
  final Rec Function(Rec body)? writeHook;

  /// Where the list sits inside `data`, e.g. 'deals' for data.deals.data.
  final String? items;

  /// For answers that are not a plain list: builds the rows from `data`.
  final List<Map<String, dynamic>> Function(dynamic data)? extract;

  /// What may be saved: 'add', 'edit', 'delete', 'decide' (approve / reject).
  final Set<String> writes;

  /// Where saving goes, when it is not the path the list is read from.
  final String? savePath;

  /// App fields the website accepts. Null means all of them; others are hidden from the form.
  final Set<String>? form;

  /// Server fields kept only so that an edit sends them back unchanged.
  final Set<String> keep;

  /// Fields that must be filled in.
  final Set<String> need;

  /// app field -> server field, used only when saving.
  final Map<String, String> send;

  /// app field -> (lookup module, server field): a chosen name is sent as its number.
  final Map<String, (String, String)> ids;

  /// Sent with every save.
  final Map<String, Object> fixed;

  /// Dropdown words the server uses, where they differ from the app's.
  final Map<String, List<String>> options;

  bool get readOnly => writes.isEmpty;
  String get writePath => savePath ?? path;

  const ModuleApi(this.path, {this.extract, this.items, this.rename = const {}, this.query = const {}, this.readHook, this.writeHook,
      this.writes = const {}, this.savePath, this.form, this.keep = const {}, this.need = const {}, this.send = const {}, this.ids = const {},
      this.fixed = const {}, this.options = const {}});
}

class ModulePlug {
  /// Modules that read and write the server. Start empty; add each id as its API goes live.
  static final Set<String> live = {
    'deals', 'leads', 'team', 'categories', 'states', 'departments', 'leave_types', //
    'viewrec', 'transferred', 'emails', 'email_templates', 'training', 'moments', 'headlines', 'tickets', //
    'leaves', 'shifts', 'holidays', 'kpis', 'jds',
  };

  /// Loaded in the background (the dashboard and dropdowns need them). The rest load when opened.
  static const background = {'deals', 'leads', 'team', 'categories', 'states', 'departments', 'leave_types', 'shifts', 'holidays', 'kpis', 'jds'};

  /// Non-module screens (dashboard, users, chat, wallet...) that are already connected.
  /// Add the navigation id (see shell.dart) when its API is wired.
  static final Set<String> liveScreens = {
    'dashboard', 'users', 'logs', 'global', 'history', 'profile', 'clock', 'myatt', 'attendance', 'announcements', 'notifications', //
    'chat', 'wallet', 'recycle', 'hr_dashboard', 'hr_work', 'hr_reports', 'hr_employees', 'hr_appeals', 'hr_settings', 'settings', 'feedback', 'floor', 'tasks', 'breaks', 'search', 'notes', 'documents', 'meetings', 'huddle', 'assistant', 'hierarchy', 'letters', 'bonuses', 'incentives', 'accounts', 'companies', 'downloads',
    'hr_performance',
  };

  /// Reading paths, and what may be saved. Saving follows the developer's endpoints.md: an action is
  /// switched on only when the app can send what the website's form needs without blanking anything.
  static const Map<String, ModuleApi> endpoints = {
    'deals': ModuleApi('web/admin/deals', items: 'deals', writes: {'add', 'delete'},
        form: {'name', 'value', 'charge_payment', 'remaining_payment', 'closed_by', 'closer_by', 'status', 'business_owner_name', 'business_number', 'business_email', 'business_address', 'services_offered'}),
    'leads': ModuleApi('web/admin/leads', items: 'leads', query: {'view': 'all', 'tab': 'all'}, rename: {'trade': 'category'}, writes: {'add', 'delete'},
        form: {'business_name', 'name', 'phone', 'email', 'trade', 'state', 'city', 'address', 'website', 'source', 'notes'},
        send: {'city': 'city_name'}, ids: {'trade': ('categories', 'business_category_id'), 'state': ('states', 'usa_state_id')}, fixed: {'lead_form': 1}, need: {'business_name', 'phone'}),
    'viewrec': ModuleApi('web/admin/viewrec', items: 'signups', rename: {'trade': 'category'}, writes: {'add', 'delete'},
        form: {'name', 'business_name', 'phone', 'email', 'trade', 'state', 'website', 'notes'},
        ids: {'trade': ('categories', 'business_category_id'), 'state': ('states', 'usa_state_id')}),
    'transferred': ModuleApi('web/admin/transferred-leads', items: 'transferred_leads', rename: {'from_agent': 'agent', 'to_closer': 'closer'}),
    'team': ModuleApi('web/admin/team', items: 'performers', rename: {'transfers': 'number_of_transferred'}),
    'email_templates': ModuleApi('web/admin/email-templates', items: 'templates', readHook: plainBody, writes: {'add', 'delete'},
        form: {'name', 'subject', 'body_html'}, writeHook: htmlBody, need: {'name', 'subject', 'body_html'}),
    'emails': ModuleApi('web/admin/emails', items: 'emails', readHook: plainBody),
    'training': ModuleApi('web/admin/training', items: 'trainings', writes: {'add', 'delete'},
        form: {'kind', 'title', 'body', 'media_url', 'is_pinned'}, writeHook: trainingBody),
    'moments': ModuleApi('web/admin/settings/moments', items: 'moments', writes: {'add', 'edit', 'delete'},
        form: {'name', 'minutes', 'message', 'is_active'}, keep: {'icon'}, writeHook: momentBody, need: {'name', 'minutes', 'message'}),
    'shifts': ModuleApi('web/admin/hr/settings', items: 'shifts', savePath: 'web/admin/hr/settings/shifts', writes: {'add', 'edit', 'delete'},
        keep: {'is_active'}, writeHook: shiftBody, need: {'name', 'start_time', 'end_time'}),
    'holidays': ModuleApi('web/admin/hr/settings', items: 'holidays', savePath: 'web/admin/hr/settings/holidays', writes: {'add', 'edit', 'delete'},
        keep: {'is_active'}, writeHook: activeBody, need: {'name', 'start_date'}),
    'departments': ModuleApi('lookups', items: 'departments', savePath: 'web/admin/hr/settings/departments', writes: {'add', 'delete'}),
    'leave_types': ModuleApi('web/admin/hr/leaves', items: 'types', savePath: 'web/admin/hr/leave-types', writes: {'add', 'edit', 'delete'},
        rename: {'paid': 'is_paid'}, keep: {'requires_attachment', 'colour', 'is_active'}, readHook: paidWord, writeHook: paidFlag),
    'leaves': ModuleApi('web/admin/hr/leaves', items: 'requests', rename: {'leave_type': 'type'}, writes: {'decide', 'delete'}, savePath: 'web/admin/hr/leaves'),
    'kpis': ModuleApi('web/admin/hr/performance', extract: kpiRows),
    'jds': ModuleApi('web/admin/hr/performance', extract: jdRows),
    'break_appeals': ModuleApi('break-appeals', writes: {'add', 'edit', 'delete'}),
    'tickets': ModuleApi('web/admin/support', items: 'tickets', rename: {'client': 'deal', 'notes': 'description'}, writes: {'edit'}, savePath: 'web/admin/support/tickets',
        form: {'status', 'priority'}, options: {'status': ['pending_verification', 'in_progress', 'resolved', 'refunded', 'chargeback'], 'priority': ['low', 'normal', 'high', 'urgent']}),
    'categories': ModuleApi('lookups', items: 'categories', savePath: 'web/admin/categories', writes: {'add', 'edit', 'delete'}, writeHook: activeBody),
    'states': ModuleApi('lookups', items: 'states', savePath: 'web/admin/usa-states', writes: {'add', 'edit', 'delete'}, writeHook: activeBody),
    'headlines': ModuleApi('web/admin/headlines', items: 'headlines', rename: {'name': 'headline'}, writes: {'add', 'edit', 'delete'}, form: {'name'}, writeHook: activeBody),
  };

  // ---- shaping what is sent
  static Rec activeBody(Rec b) => b..putIfAbsent('is_active', () => true);

  static String _hhmm(dynamic v) => RegExp(r'\d{1,2}:\d{2}').firstMatch('$v')?.group(0)?.padLeft(5, '0') ?? '$v';

  static Rec shiftBody(Rec b) {
    for (final k in ['start_time', 'end_time']) {
      if (b[k] != null) b[k] = _hhmm(b[k]);
    }
    return activeBody(b);
  }

  static Rec momentBody(Rec b) {
    if (b['is_active'] == null || b['is_active'] == '') b['is_active'] = true;
    if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch('${b['tone'] ?? ''}')) b.remove('tone');
    if ('${b['icon'] ?? ''}'.isEmpty) b.remove('icon');
    return b;
  }

  static Rec htmlBody(Rec b) {
    final t = '${b['body_html'] ?? ''}';
    b['body_html'] = t.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('\n', '<br>');
    return b;
  }

  static Rec trainingBody(Rec b) {
    b['kind'] = const {'Written': 'text', 'Recording': 'video', 'Voice note': 'voice'}['${b['kind']}'] ?? 'text';
    if ('${b['media_url'] ?? ''}'.isEmpty) b.remove('media_url');
    return b;
  }

  static Rec paidWord(Rec r) {
    if (r['paid'] is bool) r['paid'] = r['paid'] == true ? 'Paid' : 'Unpaid';
    return r;
  }

  static Rec paidFlag(Rec b) {
    b['is_paid'] = b['is_paid'] != 'Unpaid';
    return activeBody(b);
  }

  /// Emails arrive as web pages; show their words only.
  static Rec plainBody(Rec r) {
    final h = '${r['body_html'] ?? ''}';
    if (h.isNotEmpty) {
      r['body_html'] = h
          .replaceAll(RegExp(r'<(style|script)[^>]*>.*?</\1>', dotAll: true, caseSensitive: false), ' ')
          .replaceAll(RegExp(r'<br\s*/?>|</p>|</div>', caseSensitive: false), '\n')
          .replaceAll(RegExp(r'<[^>]+>'), '')
          .replaceAll('&nbsp;', ' ')
          .replaceAll('&amp;', '&')
          .replaceAll(RegExp(r'\n\s*\n+'), '\n\n')
          .trim();
    }
    return r;
  }

  static List _rows(dynamic data) => data is Map && data['rows'] is List ? data['rows'] as List : const [];
  static String _who(dynamic row) => row is Map && row['user'] is Map ? '${row['user']['name']}' : '';

  static List<Map<String, dynamic>> jdRows(dynamic data) => [
        for (final row in _rows(data))
          if (row is Map && row['jd'] is Map) {...Map<String, dynamic>.from(row['jd'] as Map), 'user': _who(row)},
      ];

  static List<Map<String, dynamic>> kpiRows(dynamic data) => [
        for (final row in _rows(data))
          if (row is Map && row['kpis'] is List)
            for (final k in row['kpis'] as List)
              if (k is Map) {...Map<String, dynamic>.from(k), 'user': _who(row)},
      ];

  static bool isReadOnly(String module) => isLive(module) && endpoints[module]!.readOnly;

  static bool isLive(String module) => live.contains(module) && endpoints.containsKey(module);

  /// Which module a drawer item shows (client pages are deals filtered by client status).
  static String? moduleForScreen(String navId) {
    if (navId.startsWith('c_')) return 'deals';
    return switch (navId) {
      'hr_leaves' => 'leaves',
      'hr_performance' => 'kpis',
      'hr_settings' => null,
      _ => endpoints.containsKey(navId) ? navId : null,
    };
  }

  static bool screenIsLive(String navId) {
    if (liveScreens.contains(navId)) return true;
    final m = moduleForScreen(navId);
    return m != null && isLive(m);
  }
}

/// Turns server JSON into app records and back. Written to tolerate small differences in the
/// developer's responses, so a surprise field never crashes a screen.
class ModuleCodec {
  /// Pull the list out of a response: `data: [...]`, `data: {data: [...]}` or `data: {items: [...]}`.
  static List<Map<String, dynamic>> listFrom(dynamic response) {
    dynamic d = response is Map && response.containsKey('data') ? response['data'] : response;
    if (d is Map) d = d['data'] ?? d['items'] ?? d['results'] ?? d['rows'] ?? const [];
    if (d is! List) return const [];
    return [for (final e in d) if (e is Map) Map<String, dynamic>.from(e)];
  }

  static Map<String, dynamic>? recordFrom(dynamic response) {
    dynamic d = response is Map && response.containsKey('data') ? response['data'] : response;
    if (d is Map && d['data'] is Map) d = d['data'];
    return d is Map ? Map<String, dynamic>.from(d) : null;
  }

  static int? lastPage(dynamic response) {
    final m = response is Map ? response['meta'] : null;
    final v = m is Map ? m['last_page'] : null;
    return v is num ? v.toInt() : int.tryParse('$v');
  }

  static Rec fromServer(ModuleConfig cfg, ModuleApi api, Map<String, dynamic> raw) {
    final inv = {for (final e in api.rename.entries) e.value: e.key};
    final out = <String, dynamic>{};
    raw.forEach((k, v) {
      final key = inv[k] ?? (k == 'created_at' ? 'createdAt' : k);
      out[key] = _readValue(v);
    });
    for (final f in cfg.fields) {
      final v = out[f.key];
      // true/false from the server for a Yes/No dropdown
      if (f.type == FT.select && f.options.contains('Yes') && f.options.contains('No') && v is bool) out[f.key] = v ? 'Yes' : 'No';
      if (v == null) out[f.key] = '';
      // amounts arrive as text ("100.00")
      if (f.type == FT.number && v is String && num.tryParse(v) != null) out[f.key] = num.parse(v);
    }
    final keep = {'id', 'createdAt', 'created_by', ...api.keep, for (final f in cfg.fields) f.key}..remove('id_card_number');
    out.removeWhere((k, _) => !keep.contains(k));
    out['id'] = '${out['id']}';
    return api.readHook?.call(out) ?? out;
  }

  static dynamic _readValue(dynamic v) {
    if (v == null) return '';
    // a related record, e.g. closed_by: {id: 4, name: "Sam"} -> "Sam"
    if (v is Map) return (v['name'] ?? v['title'] ?? v['label'] ?? '').toString();
    return v;
  }

  static Map<String, dynamic> toServer(ModuleConfig cfg, ModuleApi api, Rec rec) {
    final body = <String, dynamic>{};
    for (final f in cfg.fields) {
      if (!rec.containsKey(f.key) || (api.form != null && !api.form!.contains(f.key) && !(f.key == 'tone' && api.writeHook == ModulePlug.momentBody))) continue;
      dynamic v = rec[f.key];
      if (f.type == FT.number) v = v is num ? v : (num.tryParse('$v') ?? 0);
      if (f.type == FT.select && f.options.contains('Yes') && f.options.contains('No')) v = v == 'Yes';
      // an untouched optional box is left out rather than sent as an empty value
      if (v == '' && !api.need.contains(f.key)) continue;
      body[api.send[f.key] ?? api.rename[f.key] ?? f.key] = v;
    }
    for (final k in api.keep) {
      if (rec[k] != null && rec[k] != '') body[k] = rec[k];
    }
    body.addAll(api.fixed);
    return api.writeHook?.call(body) ?? body;
  }

  /// Download every page of a module (up to [maxPages] x 100 records).
  static Future<List<Rec>> fetchAll(ApiClient c, ModuleConfig cfg, ModuleApi api, {int maxPages = 100}) async {
    final out = <Rec>[];
    var page = 1;
    while (page <= maxPages) {
      final r = await c.get('/${api.path}', query: {...api.query, 'page': '$page', 'per_page': '100'});
      final d = api.items != null && r is Map && r['data'] is Map ? (r['data'] as Map)[api.items] : r;
      if (api.extract == null && api.items != null && d is! List && d is! Map) throw const FormatException('unexpected answer');
      final rows = api.extract != null ? api.extract!(r is Map ? r['data'] : null) : listFrom(d);
      out.addAll(rows.map((e) => fromServer(cfg, api, e)));
      final meta = d is Map && d['meta'] is Map ? d : r;
      final last = lastPage(meta);
      if (rows.isEmpty || last == null || page >= last) break;
      page++;
    }
    return out;
  }
}
