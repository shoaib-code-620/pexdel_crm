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

  /// Shown but never written: saving needs the website's form fields, which are not wired yet.
  final bool readOnly;

  const ModuleApi(this.path, {this.extract, this.items, this.readOnly = false, this.rename = const {}, this.query = const {}, this.readHook, this.writeHook});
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
    'chat', 'wallet', 'recycle', 'hr_dashboard', 'hr_work', 'hr_reports', 'hr_employees', 'hr_appeals',
  };

  /// Expected paths, taken from FULL_API_PROMPT_V2.md. Fix any that the developer named differently.
  static const Map<String, ModuleApi> endpoints = {
    'deals': ModuleApi('web/admin/deals', items: 'deals', readOnly: true),
    'leads': ModuleApi('web/admin/leads', items: 'leads', readOnly: true, query: {'view': 'all', 'tab': 'all'}, rename: {'trade': 'category'}),
    'viewrec': ModuleApi('web/admin/viewrec', items: 'signups', readOnly: true, rename: {'trade': 'category'}),
    'transferred': ModuleApi('web/admin/transferred-leads', items: 'transferred_leads', readOnly: true, rename: {'from_agent': 'agent', 'to_closer': 'closer'}),
    'team': ModuleApi('web/admin/team', items: 'performers', readOnly: true, rename: {'transfers': 'number_of_transferred'}),
    'email_templates': ModuleApi('web/admin/email-templates', items: 'templates', readOnly: true, readHook: plainBody),
    'emails': ModuleApi('web/admin/emails', items: 'emails', readOnly: true, readHook: plainBody),
    'training': ModuleApi('web/admin/training', items: 'trainings', readOnly: true),
    'moments': ModuleApi('web/admin/settings/moments', items: 'moments', readOnly: true),
    'shifts': ModuleApi('web/admin/hr/settings', items: 'shifts', readOnly: true),
    'holidays': ModuleApi('web/admin/hr/settings', items: 'holidays', readOnly: true),
    'departments': ModuleApi('lookups', items: 'departments', readOnly: true),
    'leave_types': ModuleApi('web/admin/hr/leaves', items: 'types', readOnly: true),
    'leaves': ModuleApi('web/admin/hr/leaves', items: 'requests', readOnly: true, rename: {'leave_type': 'type'}),
    'kpis': ModuleApi('web/admin/hr/performance', extract: kpiRows, readOnly: true),
    'jds': ModuleApi('web/admin/hr/performance', extract: jdRows, readOnly: true),
    'break_appeals': ModuleApi('break-appeals'),
    'tickets': ModuleApi('web/admin/support', items: 'tickets', readOnly: true, rename: {'client': 'deal', 'notes': 'description'}),
    'categories': ModuleApi('lookups', items: 'categories', readOnly: true),
    'states': ModuleApi('lookups', items: 'states', readOnly: true),
    'headlines': ModuleApi('web/admin/headlines', items: 'headlines', readOnly: true, rename: {'name': 'headline'}),
  };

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
    final keep = {'id', 'createdAt', 'created_by', for (final f in cfg.fields) f.key}..remove('id_card_number');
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
      if (!rec.containsKey(f.key)) continue;
      dynamic v = rec[f.key];
      if (f.type == FT.number) v = v is num ? v : (num.tryParse('$v') ?? 0);
      if (f.type == FT.select && f.options.contains('Yes') && f.options.contains('No')) v = v == 'Yes';
      body[api.rename[f.key] ?? f.key] = v;
    }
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
