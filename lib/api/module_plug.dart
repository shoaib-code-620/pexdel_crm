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

  const ModuleApi(this.path, {this.rename = const {}, this.query = const {}, this.readHook, this.writeHook});
}

class ModulePlug {
  /// Modules that read and write the server. Start empty; add each id as its API goes live.
  static final Set<String> live = {};

  /// Non-module screens (dashboard, users, chat, wallet...) that are already connected.
  /// Add the navigation id (see shell.dart) when its API is wired.
  static final Set<String> liveScreens = {};

  /// Expected paths, taken from FULL_API_PROMPT_V2.md. Fix any that the developer named differently.
  static const Map<String, ModuleApi> endpoints = {
    'deals': ModuleApi('deals'),
    'leads': ModuleApi('leads'),
    'viewrec': ModuleApi('viewrec'),
    'transferred': ModuleApi('transferred-leads'),
    'team': ModuleApi('sales-team'),
    'email_templates': ModuleApi('email-templates'),
    'emails': ModuleApi('emails'),
    'training': ModuleApi('training'),
    'moments': ModuleApi('moments'),
    'shifts': ModuleApi('shifts'),
    'holidays': ModuleApi('holidays'),
    'departments': ModuleApi('departments'),
    'leave_types': ModuleApi('leave-types'),
    'leaves': ModuleApi('leaves'),
    'kpis': ModuleApi('kpis'),
    'jds': ModuleApi('jds'),
    'break_appeals': ModuleApi('break-appeals'),
    'tickets': ModuleApi('tickets'),
    'categories': ModuleApi('categories'),
    'states': ModuleApi('states'),
    'headlines': ModuleApi('headlines'),
  };

  static bool isLive(String module) => live.contains(module) && endpoints.containsKey(module);

  /// Which module a drawer item shows (client pages are deals filtered by client status).
  static String? moduleForScreen(String navId) {
    if (navId.startsWith('c_')) return 'deals';
    return switch (navId) {
      'hr_leaves' => 'leaves',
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
    }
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
  static Future<List<Rec>> fetchAll(ApiClient c, ModuleConfig cfg, ModuleApi api, {int maxPages = 30}) async {
    final out = <Rec>[];
    var page = 1;
    while (page <= maxPages) {
      final r = await c.get('/${api.path}', query: {...api.query, 'page': '$page', 'per_page': '100'});
      final rows = listFrom(r);
      out.addAll(rows.map((e) => fromServer(cfg, api, e)));
      final last = lastPage(r);
      if (rows.isEmpty || last == null || page >= last) break;
      page++;
    }
    return out;
  }
}
