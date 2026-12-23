// What each website page lets you do, with the field rules from the developer's endpoints.md.
import 'package:flutter/material.dart';
import 'actions.dart';
import 'api/api_client.dart';
import 'data_screen.dart';
import 'web_forms.dart';

const _w = '/web/admin';

Tool form(String label, String Function(Map r) path, List<Field> fields, {bool put = false, Map<String, dynamic> fixed = const {}, bool Function(Map)? when}) =>
    Tool(label, (c, client, r) async {
      await webForm(c, client, label, path(r), fields, record: r, fixed: fixed, put: put);
    }, when: when);

Tool act(String label, String Function(Map r) path, {Map<String, dynamic> body = const {}, String? ask, bool del = false, bool Function(Map)? when}) =>
    Tool(label, (c, client, r) async {
      final question = ask ?? (del ? '$label "${rowTitle(r)}" on the website?' : null);
      if (question != null && !await confirm(c, question, yes: label)) return;
      if (c.mounted) await send(c, () => del ? client.delete(path(r)) : client.post(path(r), body));
    }, when: when);

Tool file(String label, String Function(Map r) path, String name, {Map<String, String>? query}) =>
    Tool(label, (c, client, r) => saveDownload(c, client, path(r), name, query: query));

Tool open(String label, Area Function(Map r) area) => Tool(label, (c, client, r) async {
      await Navigator.push(c, MaterialPageRoute(builder: (_) => DataScreen(client, area(r), pushed: true)));
    });

String _id(Map r) => '${r['id']}';

Map _map(dynamic v) => v is Map ? v : const {};
List _list(dynamic v) => v is List ? v : const [];

Map _bins(Map d) => {for (final e in _map(d['bins']).entries) '${e.key}': _list(_map(e.value)['rows'])};

Map _groups(Map d) => {for (final g in _list(d['groups'])) '${_map(g)['label']}': _list(_map(g)['items'])};

Map _staff(Map d) => {
      'employees': [
        for (final e in _list(d['employees']))
          {
            'id': _map(e)['id'], 'name': _map(e)['name'], 'designation': _map(_map(e)['employee_profile'])['designation'],
            'department': _map(_map(e)['employee_profile'])['department'], 'phone': _map(_map(e)['employee_profile'])['contact_no'],
            'status': _map(_map(e)['employee_profile'])['employment_status'], 'email': _map(e)['email'],
          },
      ],
    };

Map _targets(Map d) => {
      'kpis': [
        for (final row in _list(d['rows']))
          for (final k in _list(_map(row)['kpis']))
            {..._map(k), 'name': '${_map(_map(row)['user'])['name']}: ${_map(k)['metric']}'},
      ],
      'people': [
        for (final row in _list(d['rows'])) {'name': _map(_map(row)['user'])['name'], 'progress': _map(row)['progress'] == null ? 'No targets' : '${_map(row)['progress']}%', 'job_description': _map(row)['jd'] == null ? 'Missing' : 'Written'},
      ],
    };

/// The tree as one list per team, each person with whoever they work under.
Map _tree(Map d) {
  final out = <String, List>{};
  void walk(List into, dynamic node, String boss) {
    final n = _map(node), person = _map(n['user'] ?? n['person'] ?? n['lead'] ?? n);
    final name = '${person['name'] ?? ''}';
    if (name.isNotEmpty) into.add({'name': name, 'role': person['role'], if (boss.isNotEmpty) 'works_under': boss});
    for (final child in _list(n['children'])) {
      walk(into, child, name);
    }
  }

  for (final c in _list(d['columns'])) {
    walk(out['${_map(_map(c)['team'])['name']}'] = [], c, '');
  }
  for (final p in _list(d['noTeam'])) {
    walk(out['No team'] ??= [], p, '');
  }
  return out;
}
const _title = Field('title', 'Title', required: true, from: 'title');
const _person = Field('user_id', 'Person', kind: Kind.choice, lookup: 'users', required: true);
const _department = Field('department_id', 'Department', kind: Kind.choice, lookup: 'departments', from: 'department_id');
final _money = words(['PKR', 'USD']);

final _userFields = [
  const Field('name', 'Name', required: true, from: 'name'),
  const Field('username', 'Username', required: true, from: 'username'),
  const Field('email', 'Email', required: true, from: 'email'),
  const Field('role', 'Role', kind: Kind.choice, lookup: 'roles', required: true, from: 'role'),
  Field('team', 'Team', kind: Kind.choice, options: words(['sales', 'tech', 'none']), from: 'team'),
];

const _kpiSources = ['deals_closed', 'deals_value', 'transfers_given', 'free_signups', 'viewrec_signups', 'tickets_resolved', 'attendance_days', 'hours_worked', 'punctuality'];

final _incentive = [
  Field('kind', 'Kind', kind: Kind.choice, options: words(['target', 'bounty', 'consistency', 'allowance']), required: true, from: 'kind'),
  const Field('label', 'Name', required: true, from: 'label'),
  const Field('threshold', 'Sales needed', kind: Kind.number, from: 'threshold'),
  const Field('reward_amount', 'Reward', kind: Kind.number, from: 'reward_amount'),
  Field('reward_currency', 'Currency', kind: Kind.choice, options: _money, required: true, from: 'reward_currency'),
  const Field('salary_increment', 'Salary increase', kind: Kind.number, from: 'salary_increment'),
  const Field('months', 'Months in a row', kind: Kind.number, from: 'months'),
  const Field('note', 'Note', from: 'note'),
];

/// Pages that have their own menu entry.
final Map<String, Area> areas = {
  'breaks': Area('Calling Breaks', '$_w/team-breaks/bar', top: [
    form('Start a break', (_) => '$_w/team-breaks', [
      const Field('kind', 'Which break', kind: Kind.choice, options: {'half_1': 'First half (40 min)', 'half_2': 'Second half (20 min)'}, required: true),
      Field('team', 'Team', kind: Kind.choice, options: words(['sales', 'tech']), required: true),
    ]),
  ], row: [act('End now', (r) => '$_w/team-breaks/${_id(r)}/end', ask: 'End this break for the whole team?')]),
  'search': Area('Search', '$_w/search', search: 'q', prepare: _groups),
  'notes': Area('Notepad', '/web/notes', keys: ['notes'], top: [
    form('New note', (_) => '/web/notes', const [_title, Field('body', 'Note', kind: Kind.long)]),
  ], row: [
    form('Edit', (r) => '/web/notes/${_id(r)}', const [_title, Field('body', 'Note', kind: Kind.long, from: 'body')], put: true),
    act('Delete', (r) => '/web/notes/${_id(r)}', del: true),
  ]),
  'documents': Area('My Documents', '$_w/my-documents', keys: ['letters', 'documents'], top: [
    form('Upload a document', (_) => '$_w/my-documents', [
      Field('kind', 'Kind', kind: Kind.choice, options: words(['offer', 'joining', 'contract', 'other']), required: true),
      const Field('title', 'Title'),
      const Field('letter', 'File', kind: Kind.file, required: true),
    ]),
  ], row: [
    file('Download', (r) => '$_w/my-documents/${_id(r)}/file', 'document.pdf'),
    Tool('Sign', (c, client, r) async {
      final png = await Navigator.push<String>(c, MaterialPageRoute(builder: (_) => const SignaturePad()));
      if (png == null || !c.mounted) return;
      final name = await askText(c, 'Type your full name. It signs the document.', required: true);
      if (name == null || !c.mounted || !await confirm(c, 'I have read this document and agree to sign it.', yes: 'Sign')) return;
      if (c.mounted) await send(c, () => client.post('$_w/my-documents/${_id(r)}/sign', {'name': name, 'agree': true, 'signature': png}));
    }, when: (r) => r['signed_at'] == null),
    file('Signed certificate', (r) => '$_w/my-documents/${_id(r)}/signed', 'signed.pdf'),
  ]),
  'letters': Area('Letters', '$_w/hr/letters', keys: ['letters'], top: [
    form('Send a letter', (_) => '$_w/hr/letters', const [_person, Field('to_sign', 'Needs their signature', kind: Kind.yes), Field('letter', 'File', kind: Kind.file, required: true)]),
  ], row: [file('Download', (r) => '$_w/my-documents/${_id(r)}/file', 'letter.pdf')]),
  'hierarchy': Area('Hierarchy', '$_w/hr/hierarchy', prepare: _tree, top: [
    Tool('Move a person', (c, client, _) async {
      try {
        final users = await lookup(client, 'users');
        if (!c.mounted) return;
        final who = await pickOne(c, 'Move who?', users);
        if (who == null || !c.mounted) return;
        await webForm(c, client, 'Move ${users[who]}', '$_w/hr/hierarchy/$who', const [
          _department,
          Field('under', 'Works under', kind: Kind.choice, lookup: 'users'),
          Field('lead', 'Leads this team', kind: Kind.yes),
        ]);
      } on ApiException catch (e) {
        if (c.mounted) say(c, e.message);
      }
    }),
  ]),
  'bonuses': Area('Bonuses', '$_w/hr/bonuses', keys: ['bonuses'], top: [
    form('Give a bonus', (_) => '$_w/hr/bonuses', [
      _person,
      _title,
      const Field('amount', 'Amount', kind: Kind.number, required: true),
      Field('currency', 'Currency', kind: Kind.choice, options: _money, required: true),
      const Field('awarded_on', 'Date', kind: Kind.date),
      const Field('note', 'Note'),
      const Field('announce', 'Announce it', kind: Kind.yes),
    ]),
  ], row: [
    act('Mark paid', (r) => '$_w/hr/bonuses/${_id(r)}/paid', body: {'paid': true}),
    act('Mark unpaid', (r) => '$_w/hr/bonuses/${_id(r)}/paid', body: {'paid': false}),
    act('Delete', (r) => '$_w/hr/bonuses/${_id(r)}', del: true),
  ]),
  'incentives': Area('Incentives & Shifts', '$_w/hr/settings', keys: ['incentives', 'incentiveRules', 'incentive_rules'], top: [
    form('New incentive', (_) => '$_w/hr/settings/incentives', _incentive),
    form('Assign a shift', (_) => '$_w/hr/settings/shift-assignment', const [
      _person,
      Field('shift_id', 'Shift number', kind: Kind.number, required: true),
      Field('effective_from', 'From', kind: Kind.date, required: true),
    ]),
    form('Working day exception', (_) => '$_w/hr/settings/overrides', const [
      _person,
      Field('date', 'Date', kind: Kind.date, required: true),
      Field('is_working', 'They work that day', kind: Kind.choice, options: {'1': 'Working', '0': 'Off'}, required: true),
      Field('reason', 'Reason'),
    ]),
    form('Import attendance (CSV)', (_) => '$_w/hr/settings/import', const [Field('file', 'CSV file', kind: Kind.file, required: true), Field('reason', 'Reason', required: true)]),
  ], row: [
    form('Edit', (r) => '$_w/hr/settings/incentives/${_id(r)}', _incentive, put: true),
    act('Delete', (r) => '$_w/hr/settings/incentives/${_id(r)}', del: true),
  ]),
  'companies': Area('Companies', '$_w/companies', keys: ['companies'], top: [
    form('New company', (_) => '$_w/companies', const [
      Field('name', 'Company name', required: true),
      Field('admin_name', 'Admin name', required: true),
      Field('admin_email', 'Admin email', required: true),
      Field('admin_password', 'Admin password (8 or more)', kind: Kind.secret, required: true),
    ]),
  ], row: [
    form('Edit', (r) => '$_w/companies/${_id(r)}', const [
      Field('name', 'Company name', required: true, from: 'name'),
      Field('slug', 'Web address', from: 'slug'),
      Field('is_active', 'Active', kind: Kind.yes, from: 'is_active'),
      Field('disable_message', 'Message when off', from: 'disable_message'),
    ], put: true),
    act('Delete', (r) => '$_w/companies/${_id(r)}', del: true),
  ]),
  'accounts': Area('Accounts', '$_w/users', keys: ['users'], top: [
    form('Add a user', (_) => '$_w/users', [..._userFields, const Field('password', 'Password (8 or more)', kind: Kind.secret, required: true)]),
  ], row: [
    form('Edit', (r) => '$_w/users/${_id(r)}', [..._userFields, const Field('company_id', 'Company number', kind: Kind.number, required: true, from: 'company_id')], put: true),
    act('Approve', (r) => '$_w/users/${_id(r)}/approve', when: (r) => r['approval_status'] == 'pending'),
    form('Set password', (r) => '$_w/users/${_id(r)}/password', const [Field('password', 'New password (8 or more)', kind: Kind.secret, required: true)], put: true),
    act('Delete', (r) => '$_w/users/${_id(r)}', del: true),
  ]),
  'employees': Area('Employee Records', '$_w/hr/employees', keys: ['employees'], prepare: _staff, top: [
    form('New employee', (_) => '$_w/hr/employees', const [
      Field('name', 'Name', required: true),
      Field('username', 'Username', required: true),
      Field('email', 'Email', required: true),
      Field('employment_status', 'Status', kind: Kind.choice, options: {'probation': 'Probation', 'permanent': 'Permanent'}, required: true),
      _department,
      Field('designation', 'Job title'),
      Field('contact_no', 'Phone'),
      Field('joining_date', 'Joining date', kind: Kind.date),
      Field('monthly_salary', 'Monthly salary', kind: Kind.number),
    ]),
    file('Export CSV', (_) => '$_w/hr/employees/export', 'employees.csv'),
  ], row: [
    open('Open file', (r) => Area(rowTitle(r), '$_w/hr/employees/${r['user_id'] ?? r['id']}', top: [
          form('Correct attendance', (_) => '$_w/hr/employees/${r['user_id'] ?? r['id']}/attendance', [
            const Field('date', 'Date', kind: Kind.date, required: true),
            const Field('clock_in', 'Clock in', kind: Kind.time),
            const Field('clock_out', 'Clock out', kind: Kind.time),
            const Field('reason', 'Reason', required: true),
          ]),
          form('Add a document', (_) => '$_w/hr/employees/${r['user_id'] ?? r['id']}/documents', [
            _title,
            Field('category', 'Category', kind: Kind.choice, options: words(['education', 'other']), required: true),
            const Field('document', 'File', kind: Kind.file, required: true),
          ]),
          form('Set salary', (_) => '$_w/attendance/salary/${r['user_id'] ?? r['id']}', const [Field('monthly_salary', 'Monthly salary', kind: Kind.number, required: true)]),
          open('Payslip', (_) => Area('Payslip', '$_w/payslip/${r['user_id'] ?? r['id']}')),
        ])),
  ]),
  'targets': Area('Targets & JDs', '$_w/hr/performance', keys: ['kpis', 'people'], prepare: _targets, top: [
    form('New target', (_) => '$_w/hr/performance/kpi', [
      _person,
      const Field('period', 'Month', kind: Kind.date, required: true),
      const Field('metric', 'What is measured', required: true),
      Field('unit', 'Unit', kind: Kind.choice, options: words(['number', 'amount', 'percent']), required: true),
      Field('source', 'Counted from', kind: Kind.choice, options: words(_kpiSources)),
      const Field('target_value', 'Target', kind: Kind.number, required: true),
      const Field('counts_for_pay', 'Counts for pay', kind: Kind.yes),
    ]),
    Tool('Job description', (c, client, _) async {
      try {
        final users = await lookup(client, 'users');
        if (!c.mounted) return;
        final who = await pickOne(c, 'Whose job description?', users);
        if (who == null || !c.mounted) return;
        // ponytail: blank boxes are not sent, so they are not overwritten
        await webForm(c, client, 'Job description: ${users[who]}', '$_w/hr/performance/$who/jd', const [
          Field('title', 'Job title'),
          Field('reports_to', 'Reports to'),
          Field('purpose', 'Purpose', kind: Kind.long),
          Field('responsibilities', 'Responsibilities', kind: Kind.long),
          Field('requirements', 'Requirements', kind: Kind.long),
          Field('tools', 'Tools'),
        ]);
      } on ApiException catch (e) {
        if (c.mounted) say(c, e.message);
      }
    }),
  ], row: [
    form('Update', (r) => '$_w/hr/performance/kpi/${_id(r)}', const [
      Field('target_value', 'Target', kind: Kind.number, from: 'target_value'),
      Field('achieved_value', 'Achieved', kind: Kind.number, from: 'achieved_value'),
      Field('notes', 'Notes', from: 'notes'),
    ], put: true, when: (r) => r['_list'] == 'kpis'),
    act('Delete', (r) => '$_w/hr/performance/kpi/${_id(r)}', del: true, when: (r) => r['_list'] == 'kpis'),
  ]),
  'performers': Area('Sales Team', '$_w/team', keys: ['performers'], top: [
    form('Add a performer', (_) => '$_w/performers', const [Field('name', 'Name', required: true), Field('role', 'Role', required: true), Field('goal', 'Goal', kind: Kind.number, required: true)]),
    form('Team target', (_) => '$_w/team-targets', [
      const Field('user_id', 'Person (or whole team)', kind: Kind.choice, lookup: 'users', required: true),
      Field('source', 'Counted from', kind: Kind.choice, options: words(['deals_value', 'deals_closed', 'transfers_given', 'viewrec_signups']), required: true),
      const Field('target_value', 'Target', kind: Kind.number, required: true),
      const Field('period', 'Month', kind: Kind.date, required: true),
      const Field('notes', 'Notes'),
    ]),
  ], row: [
    form('Edit', (r) => '$_w/performers/${_id(r)}', const [
      Field('name', 'Name', required: true, from: 'name'),
      Field('role', 'Role', required: true, from: 'role'),
      Field('goal', 'Goal', kind: Kind.number, required: true, from: 'goal'),
      Field('status', 'Status', from: 'status'),
    ], put: true),
    act('Toggle closer', (r) => '$_w/performers/${_id(r)}/toggle-closer'),
    act('Delete', (r) => '$_w/performers/${_id(r)}', del: true),
  ]),
  'recycle': Area('Recycle Bin', '$_w/recycle-bin', keys: ['users', 'leads', 'transfers', 'deals', 'performers', 'companies'], prepare: _bins, row: [
    Tool('Restore', (c, client, r) async {
      final kind = const {'users': 'user', 'leads': 'lead', 'transfers': 'handover', 'handovers': 'handover', 'deals': 'deal', 'performers': 'performer', 'companies': 'company'}['${r['_list']}'];
      if (kind != null && await confirm(c, 'Restore "${rowTitle(r)}" on the website?', yes: 'Restore') && c.mounted) {
        await send(c, () => client.post('$_w/recycle-bin/$kind/${_id(r)}/restore', {}));
      }
    }),
  ], note: 'Permanent removal stays on the website.'),
  'downloads': Area('Downloads', '', top: [
    file('Deals', (_) => '$_w/deals/export', 'deals.csv'),
    file('Leads', (_) => '$_w/leads/export', 'leads.csv'),
    file('Transferred leads', (_) => '$_w/transferred-leads/export', 'transfers.csv'),
    file('Employees', (_) => '$_w/hr/employees/export', 'employees.csv'),
    file('Attendance', (_) => '$_w/attendance/export', 'attendance.csv'),
    file('Salaries', (_) => '$_w/attendance/salary-export', 'salaries.csv'),
    file('Work record', (_) => '$_w/hr/work-record/export', 'work-record.csv'),
    Tool('Monthly report', (c, client, _) async {
      final format = await pickOne(c, 'Format', const {'xlsx': 'Excel', 'pdf': 'PDF', 'csv': 'CSV'});
      if (format == null || !c.mounted) return;
      final now = DateTime.now();
      await saveDownload(c, client, '$_w/hr/reports/download', 'report.$format', body: {'report_type': 'overview', 'format': format, 'month': '${now.year}-${now.month.toString().padLeft(2, '0')}-01'});
    }),
  ], note: 'Each download follows your permissions on the website.'),
  'meetings': Area('Meetings', '$_w/tasks', query: {'view': 'meetings'}, keys: ['meetings', 'live', 'upcoming', 'past', 'body'], top: [
    form('Plan a meeting', (_) => '$_w/tasks/meetings', const [Field('title', 'Title', required: true), Field('agenda', 'Agenda', kind: Kind.long), Field('people', 'People', kind: Kind.many, lookup: 'users')]),
  ], note: 'Joining the live call needs the website.'),
};
