// Tasks. The website sends its board as page markup, so the cards are read out of it.
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'actions.dart';
import 'api/api_client.dart';
import 'theme.dart';
import 'voice_task.dart';
import 'web_forms.dart';

const taskColumns = {'todo': 'To do', 'doing': 'In progress', 'review': 'In review', 'done': 'Done'};
const taskPriorities = {'low': 'Low', 'normal': 'Normal', 'high': 'High', 'urgent': 'Urgent'};

class TaskCard {
  final int id;
  final String status, title, project, meta, people;
  const TaskCard(this.id, this.status, this.title, {this.project = '', this.meta = '', this.people = ''});
}

String _plain(String html) => html
    .replaceAll(RegExp(r'<[^>]+>'), ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&#039;', "'")
    .replaceAll('&quot;', '"')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&nbsp;', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String? _first(String html, String pattern) => RegExp(pattern, dotAll: true).firstMatch(html)?[1];

List<TaskCard> cardsFrom(String html) {
  final out = <TaskCard>[];
  for (final m in RegExp(r'<article\b([^>]*)>(.*?)</article>', dotAll: true).allMatches(html)) {
    final head = m[1]!, body = m[2]!;
    final id = int.tryParse(_first(head, r'data-id="(\d+)"') ?? '');
    if (id == null) continue;
    final meta = _first(body, r'<div class="tk-meta"[^>]*>(.*?)</div>') ?? '';
    final bits = [
      for (final s in RegExp(r'<span[^>]*>(.*?)</span>', dotAll: true).allMatches(meta))
        if (_plain(s[1]!).isNotEmpty) '${s[1]!.contains('fa-comment') ? '💬 ' : ''}${_plain(s[1]!)}',
    ];
    out.add(TaskCard(
      id,
      _first(head, r'data-status="([^"]*)"') ?? '',
      _plain(_first(body, r'<h3[^>]*>(.*?)</h3>') ?? 'Task $id'),
      project: _plain(_first(body, r'<span class="tk-project"[^>]*>(.*?)</span>') ?? ''),
      meta: bits.join('  ·  '),
      people: [for (final f in RegExp(r'class="tk-face\b[^"]*"\s+title="([^"]*)"').allMatches(body)) _plain(f[1]!)].join(', '),
    ));
  }
  return out;
}

Map _m(dynamic v) => v is Map ? v : const {};
List _l(dynamic v) => v is List ? v : const [];
String _s(dynamic v) => v == null ? '' : '$v';

String _day(dynamic v) {
  final t = DateTime.tryParse(_s(v));
  return t == null ? _s(v) : DateFormat('d MMM y').format(t.toLocal());
}

class TasksScreen extends StatefulWidget {
  final ApiClient client;
  const TasksScreen(this.client, {super.key});
  @override
  State<TasksScreen> createState() => _TasksState();
}

class _TasksState extends State<TasksScreen> {
  String view = 'mine', column = 'todo';
  List<TaskCard> cards = const [];
  List<Map> teams = const [], workers = const [];
  bool loaded = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final asked = view;
    try {
      final d = _m(_m(await widget.client.get('/web/admin/tasks', query: {'view': asked}))['data']);
      if (!mounted || asked != view) return;
      setState(() {
        cards = cardsFrom(_s(d['body']));
        teams = [for (final t in _l(d['teams'])) if (t is Map) t];
        workers = [for (final t in _l(d['workers'])) if (t is Map) t];
        loaded = true;
        error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  Future<void> _add() async {
    final made = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => _NewTask(widget.client, teams, workers));
    if (made == true) _load();
  }

  Future<void> _speak() async {
    final said = await showModalBottomSheet<String>(context: context, isScrollControlled: true, builder: (_) => const VoiceNoteSheet());
    if (said == null || !mounted) return;
    final draft = draftFrom(said, workers, teams, DateTime.now());
    final made = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => _NewTask(widget.client, teams, workers, draft: draft));
    if (made == true) {
      if (mounted) say(context, 'Task assigned');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = cards.where((c) => c.status == column).toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, 'Tasks'),
      floatingActionButton: teams.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 90),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                FloatingActionButton.extended(heroTag: 'voice', onPressed: _speak, icon: const Icon(Icons.mic), label: const Text('Voice task')),
                const SizedBox(height: 10),
                FloatingActionButton.extended(heroTag: 'new', onPressed: _add, icon: const Icon(Icons.add), label: const Text('New task')),
              ]),
            ),
      body: RefreshIndicator(
        color: brand,
        onRefresh: _load,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 180), children: [
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'mine', label: Text('My tasks')), ButtonSegment(value: 'all', label: Text('All tasks'))],
            selected: {view},
            onSelectionChanged: (v) {
              setState(() { view = v.first; loaded = false; });
              _load();
            },
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            for (final c in taskColumns.entries)
              ChoiceChip(
                label: Text('${c.value} ${cards.where((t) => t.status == c.key).length}'),
                labelStyle: TextStyle(color: column == c.key ? Colors.white : ink, fontWeight: FontWeight.w700),
                checkmarkColor: Colors.white,
                selected: column == c.key,
                onSelected: (_) => setState(() => column = c.key),
              ),
          ]),
          if (error != null) Padding(padding: const EdgeInsets.all(16), child: Text(error!)) else if (!loaded) const LinearProgressIndicator(color: brand),
          if (loaded && shown.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('Nothing here.')),
          for (final t in shown)
            Card(
              child: ListTile(
                title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([t.project, t.people, t.meta].where((e) => e.isNotEmpty).join('\n')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => TaskScreen(widget.client, t.id)));
                  _load();
                },
              ),
            ),
        ]),
      ),
    );
  }
}

class _NewTask extends StatefulWidget {
  final ApiClient client;
  final List<Map> teams, workers;
  final TaskDraft? draft;
  const _NewTask(this.client, this.teams, this.workers, {this.draft});
  @override
  State<_NewTask> createState() => _NewTaskState();
}

class _NewTaskState extends State<_NewTask> {
  final title = TextEditingController(), details = TextEditingController();
  Map? team;
  Object? person;
  String priority = 'normal';
  DateTime? due;
  String? error;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    if (d == null) return;
    title.text = d.title;
    details.text = d.details;
    team = d.team;
    person = d.person;
    priority = d.priority;
    due = d.due;
  }

  Future<void> _save() async {
    if (title.text.trim().isEmpty || team == null) return setState(() => error = 'A title and a team are needed');
    setState(() { busy = true; error = null; });
    Map<String, dynamic> body(Object teamValue) => {
          'title': title.text.trim(),
          'team': teamValue,
          if (details.text.trim().isNotEmpty) 'details': details.text.trim(),
          if (person != null) 'primary': person,
          'priority': priority,
          if (due != null) 'due_on': DateFormat('yyyy-MM-dd').format(due!),
        };
    try {
      try {
        await widget.client.post('/web/admin/tasks', body(team!['id']));
      } on ApiException catch (e) {
        // the website may name teams by their short code; a refused request creates nothing
        if (e.status != 422 || _s(team!['code']).isEmpty) rethrow;
        await widget.client.post('/web/admin/tasks', body(team!['code']));
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() { error = e.message; busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.draft == null ? 'New task' : 'Check and assign', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(controller: title, decoration: const InputDecoration(labelText: 'Title')),
            const SizedBox(height: 10),
            TextField(controller: details, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Description')),
            const SizedBox(height: 10),
            DropdownButtonFormField<Map>(initialValue: team, isExpanded: true, decoration: const InputDecoration(labelText: 'Owning team'), items: [for (final t in widget.teams) DropdownMenuItem(value: t, child: Text(_s(t['name'])))], onChanged: (v) => team = v),
            const SizedBox(height: 10),
            DropdownButtonFormField<Object>(initialValue: person, isExpanded: true, decoration: const InputDecoration(labelText: 'Primary person (optional)'), items: [for (final w in widget.workers) DropdownMenuItem(value: w['id'] as Object, child: Text(_s(w['name'])))], onChanged: (v) => person = v),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(initialValue: priority, isExpanded: true, decoration: const InputDecoration(labelText: 'Priority'), items: [for (final p in taskPriorities.entries) DropdownMenuItem(value: p.key, child: Text(p.value))], onChanged: (v) => priority = v ?? 'normal'),
            TextButton.icon(
              icon: const Icon(Icons.event),
              label: Text(due == null ? 'Set a due date' : 'Due ${DateFormat('d MMM y').format(due!)}'),
              onPressed: () async {
                final now = DateTime.now();
                final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 730)), initialDate: now);
                if (d != null) setState(() => due = d);
              },
            ),
            if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : _save, child: Text(busy ? 'Saving…' : widget.draft == null ? 'Add task' : 'Assign task'))),
          ]),
        ),
      );
}

/// The buttons that make sense for where the task stands. The website has the final say.
Map<String, String> taskMoves(String status, bool blocked) => blocked
    ? {'unblock': 'Unblock'}
    : switch (status) {
        'todo' => {'accept': 'Accept', 'start': 'Start', 'decline': 'Decline'},
        'doing' => {'submit': 'Hand in for review', 'block': 'Blocked'},
        'review' => {'approve': 'Approve', 'changes': 'Ask for changes'},
        'done' => const {},
        _ => {'accept': 'Accept', 'start': 'Start'},
      };

class TaskScreen extends StatefulWidget {
  final ApiClient client;
  final int id;
  const TaskScreen(this.client, this.id, {super.key});
  @override
  State<TaskScreen> createState() => _TaskState();
}

class _TaskState extends State<TaskScreen> {
  Map task = const {};
  bool loaded = false;
  String? error;
  final comment = TextEditingController();

  String get base => '/web/admin/tasks/${widget.id}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = _m(_m(await widget.client.get(base))['data']);
      if (mounted) setState(() { task = _m(d['task']); loaded = true; error = null; });
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  Future<bool> _do(Future<dynamic> Function() call) async {
    final ok = await send(context, call);
    await _load();
    return ok;
  }

  Future<void> _act(String what) async {
    final body = <String, dynamic>{'do': what};
    if (what == 'block' || what == 'decline') {
      final r = await askText(context, what == 'block' ? 'What is it waiting for?' : 'Why are you declining?', required: true);
      if (r == null) return;
      body['reason'] = r;
    } else if (what == 'changes') {
      final r = await askText(context, 'What needs to change?', required: true);
      if (r == null) return;
      body['feedback'] = r;
    }
    if (mounted) await _do(() => widget.client.post('$base/act', body));
  }

  Widget _line(String k, String v) => v.isEmpty ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text('$k:  $v', style: const TextStyle(fontSize: 14)));

  @override
  Widget build(BuildContext context) {
    final status = _s(task['status']);
    final checks = _l(task['checks']), events = _l(task['events']), links = _l(task['links']);
    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(backgroundColor: paper, title: const Text('Task', style: TextStyle(fontWeight: FontWeight.w800))),
      body: SafeArea(
        child: error != null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!)))
            : !loaded
                ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(color: brand))
                : ListView(padding: const EdgeInsets.all(16), children: [
                    Text(_s(task['title']), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Align(alignment: Alignment.centerLeft, child: StatusChip(task['blocked_at'] != null ? 'Blocked' : taskColumns[status] ?? status)),
                    const SizedBox(height: 8),
                    _line('Team', _s(_m(task['department'])['name'])),
                    _line('Project', _s(_m(task['project'])['name'])),
                    _line('Given by', _s(_m(task['creator'])['name'])),
                    _line('People', [for (final p in _l(task['people'])) _s(_m(p)['name'])].join(', ')),
                    _line('Reviewer', _s(_m(task['reviewer'])['name'])),
                    _line('Priority', taskPriorities[_s(task['priority'])] ?? _s(task['priority'])),
                    _line('Due', task['due_on'] == null ? '' : _day(task['due_on'])),
                    _line('Waiting for', _s(task['blocked_reason'])),
                    _line('Description', _s(task['details'])),
                    _line('Done when', _s(task['criteria'])),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final a in taskMoves(status, task['blocked_at'] != null).entries) FilledButton(onPressed: () => _act(a.key), child: Text(a.value)),
                      if (status == 'doing') ...[
                        OutlinedButton(onPressed: () => _act('timer_on'), child: const Text('Start timer')),
                        OutlinedButton(onPressed: () => _act('timer_off'), child: const Text('Stop timer')),
                      ],
                      OutlinedButton(
                        onPressed: () async {
                          final to = await pickOne(context, 'Move to', taskColumns);
                          if (to != null && mounted) _do(() => widget.client.post('$base/move', {'status': to}));
                        },
                        child: const Text('Move'),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          if (await webForm(context, widget.client, 'Add a link or file', '$base/links', const [Field('label', 'Name'), Field('url', 'Link (https://…)'), Field('file', 'File', kind: Kind.file)])) _load();
                        },
                        child: const Text('Attach'),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          if (!await confirm(context, 'Delete this task on the website?', yes: 'Delete') || !context.mounted) return;
                          if (await send(context, () => widget.client.delete(base)) && context.mounted) Navigator.pop(context);
                        },
                        child: const Text('Delete'),
                      ),
                    ]),
                    const SectionTitle('Checklist'),
                    for (final c in checks)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(_s(_m(c)['body'])),
                        value: _m(c)['done_at'] != null || _m(c)['done'] == true || _m(c)['is_done'] == true,
                        onChanged: (v) => _do(() => widget.client.post('/web/admin/tasks/checks/${_m(c)['id']}', {'done': v == true})),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('Add a line'),
                        onPressed: () async {
                          final t = await askText(context, 'Checklist line', required: true);
                          if (t != null && mounted) _do(() => widget.client.post('$base/checks', {'body': t}));
                        },
                      ),
                    ),
                    if (links.isNotEmpty) const SectionTitle('Links and files'),
                    for (final l in links) Text('${_s(_m(l)['label'])} ${_s(_m(l)['url'])}'.trim()),
                    const SectionTitle('Comments and history'),
                    for (final e in events)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${_s(_m(_m(e)['user'])['name'])}  ·  ${_day(_m(e)['created_at'])}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.black54)),
                          Text(_s(_m(e)['body']).isNotEmpty ? _s(_m(e)['body']) : _s(_m(e)['kind']).replaceAll('_', ' ')),
                        ]),
                      ),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: TextField(controller: comment, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Write a comment'))),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        icon: const Icon(Icons.send_rounded),
                        onPressed: () async {
                          final t = comment.text.trim();
                          if (t.isNotEmpty && await _do(() => widget.client.post('$base/comment', {'body': t}))) comment.clear();
                        },
                      ),
                    ]),
                  ]),
      ),
    );
  }
}
