// Read-only screens that show the website's own answer for pages that are not simple lists.
import 'package:flutter/material.dart';
import 'api/api_client.dart';
import 'theme.dart';

class ServerRow {
  final String title, sub, trail;
  const ServerRow(this.title, [this.sub = '', this.trail = '']);
}

typedef Sections = Map<String, List<ServerRow>>;

class ServerPage extends StatefulWidget {
  final ApiClient client;
  final String title, path;
  final Sections Function(dynamic data) build;
  final String? note;
  const ServerPage(this.client, this.title, this.path, this.build, {this.note, super.key});
  @override
  State<ServerPage> createState() => _ServerPageState();
}

class _ServerPageState extends State<ServerPage> {
  Sections? data;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.client.get(widget.path);
      final built = widget.build(r is Map ? r['data'] : null);
      if (mounted) setState(() { data = built; error = null; });
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'This page could not be read. Please use the website for now.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, widget.title),
      body: RefreshIndicator(
        color: brand,
        onRefresh: _load,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 140), children: [
          if (widget.note != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(widget.note!, style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600))),
          if (error != null)
            Padding(padding: const EdgeInsets.only(top: 24), child: Text(error!, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)))
          else if (d == null)
            const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: brand))
          else
            for (final s in d.entries) ...[
              SectionTitle(s.key),
              if (s.value.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Nothing here yet.', style: TextStyle(color: Colors.black45))),
              for (final r in s.value)
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: hair)),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                      if (r.sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(r.sub, style: const TextStyle(color: Colors.black54, fontSize: 12.5))),
                    ])),
                    if (r.trail.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 10), child: Text(r.trail, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
                  ]),
                ),
            ],
        ]),
      ),
    );
  }
}

// ---- what each page shows. Every reader tolerates missing or unexpected fields.

Map _m(dynamic v) => v is Map ? v : const {};
List _l(dynamic v) => v is List ? v : v is Map ? (v['data'] is List ? v['data'] as List : v.values.toList()) : const [];
String _s(dynamic v) => v == null ? '' : '$v';
String _join(List<dynamic> parts) => parts.map(_s).where((p) => p.isNotEmpty).join('  ·  ');
num _n(dynamic v) => v is num ? v : num.tryParse(_s(v)) ?? 0;
String _who(dynamic row) => _s(_m(_m(row)['user'])['name']);

Sections chatPage(dynamic d) => {
      'Conversations': [
        for (final t in _l(_m(d)['threads']))
          ServerRow(_s(_m(t)['name']).isEmpty ? _s(_m(t)['member_names']) : _s(_m(t)['name']),
              _join(['${_n(_m(t)['messages_count'])} messages', _m(t)['last_message_at']]),
              _n(_m(t)['unread_count']) > 0 ? '${_n(_m(t)['unread_count'])} new' : ''),
      ],
      'People': [for (final p in _l(_m(d)['people'])) ServerRow(_s(_m(p)['name']), '', _m(p)['online'] == true ? 'Online' : '')],
    };

Sections walletPage(dynamic d) {
  final p = _m(_m(d)['pay']);
  ServerRow amount(String label, String key) => ServerRow(label, '', money(_n(p[key])));
  ServerRow count(String label, String key) => ServerRow(label, '', '${_n(p[key])}');
  return {
    'Pay for ${_s(_m(d)['month'])}': [
      amount('Net salary', 'net_salary'), amount('Monthly salary', 'monthly_salary'), amount('Earned so far', 'earned'),
      amount('Transfer bonus', 'transfer_bonus'), amount('Absent deduction', 'absent_deduction'), amount('Late deduction', 'late_deduction'),
    ],
    'Attendance': [
      count('Working days', 'working_days'), count('Present', 'present_days'), count('Absent', 'absent_days'),
      count('Late', 'late_days'), count('Leave', 'leave_days'), count('Half days', 'half_days'),
    ],
  };
}

Sections recyclePage(dynamic d) => {
      for (final bin in _m(_m(d)['bins']).values)
        _s(_m(bin)['label']): [
          for (final r in _l(_m(bin)['rows']))
            ServerRow(
              _s(_m(r)['name'] ?? _m(r)['title'] ?? _m(r)['business_name'] ?? _m(r)['customer_name'] ?? _m(r)['label'] ?? 'Record'),
              _join([_m(r)['deleted_at'] ?? _m(r)['when'] ?? _m(r)['sub'] ?? _m(r)['detail']]),
            ),
        ],
    };

Sections hrDashboardPage(dynamic d) {
  final c = _m(_m(d)['counts']);
  return {
    'Today ${_s(_m(d)['date'])}': [
      for (final e in const {'present_total': 'Present', 'late_total': 'Late', 'absent': 'Absent', 'on_leave': 'On leave', 'half_day': 'Half day'}.entries)
        ServerRow(e.value, '', '${_n(c[e.key])}'),
    ],
    'Staff': [
      for (final t in _l(_m(d)['today']))
        ServerRow(_who(t), _join([_m(t)['department'], _m(_m(t)['row'])['clock_in']]), _s(_m(t)['status']).replaceAll('_', ' ')),
    ],
  };
}

Sections workRecordPage(dynamic d) {
  final report = _m(_m(d)['report']), tot = _m(report['totals']);
  return {
    'Totals ${_s(_m(d)['from'])} to ${_s(_m(d)['to'])}': [
      ServerRow('Deals won', '', '${_n(tot['deals_won'])}'), ServerRow('Revenue', '', money(_n(tot['revenue']))),
      ServerRow('Transfers given', '', '${_n(tot['transfers_given'])}'), ServerRow('Tickets resolved', '', '${_n(tot['tickets_resolved'])}'),
    ],
    'By person': [
      for (final r in _l(report['rows']))
        ServerRow(_who(r),
            _join([_m(r)['department'], '${_n(_m(r)['days_present'])} days', '${_n(_m(r)['hours']).toStringAsFixed(1)} h', '${_n(_m(r)['transfers_given'])} transfers', '${_n(_m(r)['deals_won'])} deals']),
            money(_n(_m(r)['revenue']))),
    ],
  };
}

Sections reportsPage(dynamic d) {
  final p = _m(_m(d)['picture']);
  return {
    'Month ${_s(_m(d)['month'])}': [
      ServerRow('Attendance rate', '', '${_n(p['rate'])}%'), ServerRow('Late', '', '${_n(p['late'])}'),
      ServerRow('Absent', '', '${_n(p['absent'])}'), ServerRow('On leave', '', '${_n(p['leave'])}'),
    ],
    'By person': [
      for (final r in _l(p['people']))
        ServerRow(_who(r), _join(['Present ${_n(_m(r)['present'])}', 'Late ${_n(_m(r)['late'])}', 'Absent ${_n(_m(r)['absent'])}', 'Leave ${_n(_m(r)['leave'])}']), '${_n(_m(r)['hours']).toStringAsFixed(1)} h'),
    ],
  };
}

Sections employeesPage(dynamic d) {
  final st = _m(_m(d)['stats']);
  return {
    'Summary': [
      ServerRow('Employees', '', '${_n(st['total'])}'), ServerRow('Permanent', '', '${_n(st['permanent'])}'),
      ServerRow('On probation', '', '${_n(st['probation'])}'), ServerRow('Files incomplete', '', '${_n(st['incomplete'])}'),
    ],
    'People': [
      for (final e in _l(_m(d)['employees']))
        ServerRow(_s(_m(e)['name']),
            _join([_m(_m(e)['employee_profile'])['designation'], _m(_m(e)['employee_profile'])['department'], _m(_m(e)['employee_profile'])['contact_no']]),
            _s(_m(_m(e)['employee_profile'])['employment_status'])),
    ],
  };
}

Sections appealsPage(dynamic d) {
  dynamic list = d;
  if (d is Map) list = d['appeals'] ?? d['requests'] ?? d.values.firstWhere((v) => v is List, orElse: () => const []);
  return {
    'Waiting for a decision': [
      for (final a in _l(list))
        ServerRow(_who(a).isEmpty ? _s(_m(a)['user_name'] ?? _m(a)['name'] ?? 'Request') : _who(a), _join([_m(a)['reason'], _m(a)['created_at']]), _s(_m(a)['status'])),
    ],
  };
}
