// A screen over one website page: lists what the page holds and offers the documented actions.
import 'package:flutter/material.dart';
import 'api/api_client.dart';
import 'theme.dart';

class Tool {
  final String label;
  final Future<void> Function(BuildContext c, ApiClient client, Map row) run;
  final bool Function(Map row)? when;
  const Tool(this.label, this.run, {this.when});
}

class Area {
  final String title, path;
  final List<String> keys; // where the records sit in the answer; row actions only apply there
  final List<Tool> top, row;
  final String? search; // query name when the page searches as you type
  final String? note;
  final Map<String, dynamic>? query;
  final Map Function(Map data)? prepare; // reshapes a page into named lists
  const Area(this.title, this.path, {this.keys = const [], this.top = const [], this.row = const [], this.search, this.note, this.query, this.prepare});
}

final _hidden = RegExp(r'card|cvv|password|token|secret|avatar|verified|email_notifications|seen|sales_performer|disable_message|viewrec_code|reports_to_id|^position$|^face$|^_|^id$|_id$|^created_at$|^updated_at$|^deleted_at$|^me$|permissions|^csrf|^ready$|signature');

String plainText(String html) => html
    .replaceAll(RegExp(r'<(script|style|svg)[^>]*>.*?</\1>', dotAll: true), '')
    .replaceAll(RegExp(r'</(p|div|tr|li|h\d)>|<br[^>]*>'), '\n')
    .replaceAll(RegExp(r'<[^>]+>'), ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&#039;', "'")
    .replaceAll('&quot;', '"')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll(RegExp(r'[ \t]+'), ' ')
    .replaceAll(RegExp(r'\n\s*\n+'), '\n')
    .trim();

String _label(String k) => k.isEmpty ? k : '${k[0].toUpperCase()}${k.substring(1).replaceAll('_', ' ')}';

String _show(dynamic v) {
  if (v is bool) return v ? 'Yes' : 'No';
  if (v is Map) return '${v['name'] ?? v['title'] ?? ''}';
  if (v is List) return v.map(_show).where((e) => e.isNotEmpty).join(', ');
  final s = v == null ? '' : '$v';
  if (s.contains('<')) return plainText(s);
  return RegExp(r'^\d{4}-\d\d-\d\dT').hasMatch(s) ? s.substring(0, 10) : s;
}

String rowTitle(Map m) {
  for (final k in const ['name', 'title', 'label', 'subject', 'business_name', 'customer_name', 'full_name', 'metric', 'month', 'date']) {
    if (_show(m[k]).isNotEmpty) return _show(m[k]);
  }
  final who = _show(m['user']);
  return who.isNotEmpty ? who : 'Record ${m['id'] ?? ''}';
}

List<MapEntry<String, String>> rowFacts(Map m) => [
      for (final e in m.entries)
        if (!_hidden.hasMatch('${e.key}') && _show(e.value).isNotEmpty && _show(e.value) != rowTitle(m)) MapEntry(_label('${e.key}'), _show(e.value)),
    ];

class DataScreen extends StatefulWidget {
  final ApiClient client;
  final Area area;
  final bool pushed;
  const DataScreen(this.client, this.area, {this.pushed = false, super.key});
  @override
  State<DataScreen> createState() => _DataState();
}

class _DataState extends State<DataScreen> {
  dynamic data;
  String? error;
  bool loaded = false;
  String query = '';

  @override
  void initState() {
    super.initState();
    if (widget.area.search == null && widget.area.path.isNotEmpty) {
      _load();
    } else {
      loaded = true;
    }
  }

  Future<void> _load() async {
    final a = widget.area, asked = query;
    if (a.path.isEmpty) return;
    if (a.search != null && asked.trim().length < 2) return;
    try {
      final r = await widget.client.get(a.path, query: a.search != null ? {a.search!: asked} : a.query?.map((k, v) => MapEntry(k, '$v')));
      var d = r is Map ? r['data'] : r;
      if (a.prepare != null && d is Map) d = a.prepare!(d);
      if (mounted && asked == query) setState(() { data = d; loaded = true; error = null; });
    } on ApiException catch (e) {
      if (mounted) setState(() { error = e.message; loaded = true; });
    }
  }

  Future<void> _run(Tool t, Map row) async {
    await t.run(context, widget.client, row);
    if (mounted) _load();
  }

  Widget _row(Map m, bool actions) {
    final facts = rowFacts(m);
    final tools = actions ? widget.area.row.where((t) => t.when?.call(m) ?? true).toList() : const <Tool>[];
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        title: Text(rowTitle(m), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: facts.isEmpty ? null : Text(facts.take(2).map((f) => f.value).join('  ·  '), maxLines: 2, overflow: TextOverflow.ellipsis),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final f in facts) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text('${f.key}: ${f.value}')),
          if (tools.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 8, runSpacing: 8, children: [for (final t in tools) OutlinedButton(onPressed: () => _run(t, m), child: Text(t.label))]),
            ),
        ],
      ),
    );
  }

  /// Everything the page holds: the main list first, then its other lists and figures.
  List<Widget> _content() {
    final a = widget.area, d = data;
    final out = <Widget>[];
    void list(String? heading, List items, bool actions, [String from = '']) {
      if (heading != null) out.add(SectionTitle(heading));
      for (final e in items.take(200)) {
        out.add(e is Map ? _row({...e, '_list': from}, actions) : Text(_show(e)));
      }
    }

    if (d is List) {
      list(null, d, true);
    } else if (d is Map) {
      for (final e in d.entries) {
        final k = '${e.key}';
        // a page with named lists shows those only, not the pick-lists that come with it
        if (_hidden.hasMatch(k) || (a.keys.isNotEmpty && !a.keys.contains(k))) continue;
        var v = e.value;
        if (v is Map && v['data'] is List) v = v['data'];
        final main = a.keys.contains(k);
        if (v is List && v.isNotEmpty && v.first is Map) {
          list(main && a.keys.length == 1 ? null : _label(k), v, main, k);
        } else if (v is Map && v.isNotEmpty) {
          if (v.values.every((x) => x is List)) {
            for (final g in v.entries) {
              if ((g.value as List).isNotEmpty) list('${_label(k)}: ${g.key}', g.value as List, main, k);
            }
          } else if (main) {
            out.add(_row(v, true));
          } else {
            out.addAll([SectionTitle(_label(k)), for (final f in rowFacts(v)) Text('${f.key}: ${f.value}')]);
          }
        } else if (v is String && v.contains('<')) {
          final t = plainText(v);
          if (t.isNotEmpty) out.add(Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(t)));
        } else if (v is num || (v is String && v.isNotEmpty)) {
          out.add(Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text('${_label(k)}: ${_show(v)}')));
        }
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.area;
    final content = loaded && error == null ? _content() : const <Widget>[];
    final body = RefreshIndicator(
      color: brand,
      onRefresh: _load,
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 180), children: [
        if (a.search != null)
          TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Type at least 2 letters'),
            onChanged: (v) {
              query = v;
              _load();
            },
          ),
        if (a.note != null) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(a.note!, style: const TextStyle(color: Colors.black54))),
        if (a.top.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: [for (final t in a.top) FilledButton(onPressed: () => _run(t, const {}), child: Text(t.label))]),
        const SizedBox(height: 8),
        if (!loaded) const LinearProgressIndicator(color: brand),
        if (error != null) Padding(padding: const EdgeInsets.all(16), child: Text(error!)),
        if (loaded && error == null && content.isEmpty && a.search == null) const Padding(padding: EdgeInsets.all(20), child: Text('Nothing here yet.')),
        ...content,
      ]),
    );
    return Scaffold(
      backgroundColor: widget.pushed ? paper : Colors.transparent,
      appBar: widget.pushed ? AppBar(backgroundColor: paper, title: Text(a.title, style: const TextStyle(fontWeight: FontWeight.w800))) : topBar(context, a.title),
      body: SafeArea(top: false, child: body),
    );
  }
}
