// The meetings page: start one, or walk into one that is on.
import 'package:flutter/material.dart';
import 'api/api_client.dart';
import 'chat_text.dart';
import 'meeting_room.dart';
import 'theme.dart';
import 'web_forms.dart';

/// Every meeting number mentioned in an answer or a page of the website.
List<int> meetingIds(dynamic answer) {
  final found = <int>{};
  void look(dynamic v, String key) {
    if (v is String) {
      for (final m in RegExp(r'meetings\\?/(\d+)').allMatches(v)) {
        found.add(int.parse(m[1]!));
      }
    } else if (v is List) {
      for (final e in v) {
        // the pulse and the "created" note list meetings by their number
        if ((key == 'data' || key == 'created') && e is Map && e['id'] is int) found.add(e['id'] as int);
        look(e, key);
      }
    } else if (v is Map) {
      if (key == 'meeting' && v['id'] is int) found.add(v['id'] as int);
      // the pulse also answers as {meeting number: [who is in it]}
      if (key == 'data' && v.entries.every((e) => int.tryParse('${e.key}') != null && e.value is List)) {
        for (final k in v.keys) {
          found.add(int.parse('$k'));
        }
      }
      v.forEach((k, e) => look(e, '$k'));
    }
  }

  look(answer, '');
  return found.toList();
}

class MeetingsScreen extends StatefulWidget {
  final ApiClient client;
  const MeetingsScreen(this.client, {super.key});
  @override
  State<MeetingsScreen> createState() => _MeetingsState();
}

class _MeetingsState extends State<MeetingsScreen> {
  List<({int id, String title, String status})> meetings = const [];
  bool loaded = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<int>> _ids() async {
    final page = await widget.client.get('/web/admin/tasks', query: {'view': 'meetings'});
    final pulse = await widget.client.get('/web/admin/tasks/meetings/pulse');
    return {...meetingIds(pulse), ...meetingIds(page)}.toList()..sort((a, b) => b.compareTo(a));
  }

  Future<void> _load() async {
    try {
      final found = <({int id, String title, String status})>[];
      for (final id in (await _ids()).take(24)) {
        if (found.length >= 8) break;
        try {
          final r = await widget.client.get('/web/admin/tasks/meetings/$id');
          final d = r is Map && r['data'] is Map ? r['data'] as Map : const {};
          final m = d['meeting'] is Map ? d['meeting'] as Map : d;
          if (ringFrom('${m['title']}') != null) continue; // a phone call, not a meeting
          found.add((id: id, title: '${m['title'] ?? 'Meeting $id'}', status: '${m['status'] ?? ''}'));
        } on ApiException catch (_) {
          // one that is not open to this person
        }
      }
      if (mounted) setState(() { meetings = found; loaded = true; error = null; });
    } on ApiException catch (e) {
      if (mounted) setState(() { error = e.message; loaded = true; });
    }
  }

  Future<void> _open(int id) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => MeetingRoom(widget.client, id)));
    _load();
  }

  Future<void> _start() async {
    dynamic answer;
    final made = await webForm(context, widget.client, 'Start a meeting', '/web/admin/tasks/meetings', const [
      Field('title', 'Title', required: true),
      Field('agenda', 'Agenda', kind: Kind.long),
      Field('people', 'Invite', kind: Kind.many, lookup: 'users'),
    ], answered: (r) => answer = r);
    if (!made || !mounted) return;
    var ids = meetingIds(answer);
    if (ids.isEmpty) {
      try {
        ids = await _ids(); // newest first
      } on ApiException catch (_) {}
    }
    if (mounted && ids.isNotEmpty) await _open(ids.first);
    _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: topBar(context, 'Meetings'),
        floatingActionButton: Padding(padding: const EdgeInsets.only(bottom: 90), child: FloatingActionButton.extended(onPressed: _start, icon: const Icon(Icons.video_call), label: const Text('Start a meeting'))),
        body: RefreshIndicator(
          color: brand,
          onRefresh: _load,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 180), children: [
            if (!loaded) const LinearProgressIndicator(color: brand),
            if (error != null) Padding(padding: const EdgeInsets.all(16), child: Text(error!)),
            if (loaded && error == null && meetings.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('No meeting is on. Start one, or pull down to look again.')),
            for (final m in meetings)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.groups_outlined),
                  title: Text(m.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: m.status.isEmpty ? null : Text(m.status),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(m.id),
                ),
              ),
          ]),
        ),
      );
}
