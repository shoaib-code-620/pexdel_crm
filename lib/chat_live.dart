// Team chat on the website's own chat endpoints.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'actions.dart';
import 'api/api_client.dart';
import 'theme.dart';
import 'web_forms.dart';

Map _m(dynamic v) => v is Map ? v : const {};
List _l(dynamic v) => v is List ? v : v is Map && v['data'] is List ? v['data'] as List : const [];
int? _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

class ChatMessage {
  final int id;
  final String text, sender, time;
  final bool mine;
  const ChatMessage(this.id, this.text, this.sender, this.time, this.mine);
}

String _when(dynamic v) {
  final t = DateTime.tryParse('${v ?? ''}')?.toLocal();
  if (t == null) return '${v ?? ''}';
  return DateFormat(DateUtils.isSameDay(t, DateTime.now()) ? 'h:mm a' : 'd MMM, h:mm a').format(t);
}

/// Reads the messages of one conversation, whatever the list is wrapped in.
List<ChatMessage> messagesFrom(dynamic response, int? myId) {
  dynamic d = _m(response)['data'] ?? response;
  if (d is Map && d['messages'] != null) d = d['messages'];
  final out = <ChatMessage>[];
  for (final e in _l(d)) {
    final m = _m(e);
    final id = _i(m['id']);
    if (id == null) continue;
    final who = _m(m['user'] ?? m['sender']);
    final from = _i(m['user_id'] ?? m['sender_id'] ?? who['id']);
    var text = '${m['body'] ?? m['text'] ?? m['message'] ?? ''}';
    final file = m['attachment'] ?? m['attachment_url'] ?? m['attachment_path'];
    if (file != null && '$file'.isNotEmpty) text = text.isEmpty ? '📎 Attachment (open on the website)' : '$text\n📎 Attachment';
    if (m['deleted'] == true || m['deleted_at'] != null || m['is_deleted'] == true) text = 'Message deleted';
    if (text.isEmpty) text = m['task_id'] != null ? 'Task (open on the website)' : 'Message (open on the website)';
    final mine = m['is_mine'] == true || m['mine'] == true || (myId != null && from == myId);
    out.add(ChatMessage(id, text, '${who['name'] ?? m['sender_name'] ?? m['user_name'] ?? m['name'] ?? ''}', _when(m['created_at'] ?? m['time']), mine));
  }
  out.sort((a, b) => a.id.compareTo(b.id));
  return out;
}

String threadName(Map t, [String myName = '']) {
  for (final v in [t['name'], _m(t['with'])['name']]) {
    if (v != null && '$v'.isNotEmpty) return '$v';
  }
  // the member list includes me: show the other people
  final members = '${t['member_names'] ?? ''}'.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  final others = members.where((e) => e != myName).toList();
  if (others.isNotEmpty) return others.join(', ');
  return 'Conversation';
}

class LiveChatScreen extends StatefulWidget {
  final ApiClient client;
  const LiveChatScreen(this.client, {super.key});
  @override
  State<LiveChatScreen> createState() => _LiveChatState();
}

class _LiveChatState extends State<LiveChatScreen> {
  List<Map> threads = const [], people = const [];
  int? myId;
  String myName = '';
  bool loaded = false;
  String? error;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) _load();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = _m(_m(await widget.client.get('/web/chat'))['data']);
      if (!mounted) return;
      setState(() {
        threads = [for (final t in _l(d['threads'])) if (t is Map) t];
        people = [for (final p in _l(d['people'])) if (p is Map) p];
        myId = _i(_m(d['me'])['id']);
        myName = '${_m(d['me'])['name'] ?? ''}';
        loaded = true;
        error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  Future<void> _open(int id, String name) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ConversationScreen(widget.client, id, name, myId)));
    _load();
  }

  Future<void> _start(Map person) async {
    final pid = _i(person['id']);
    final name = '${person['name'] ?? ''}';
    if (pid == null) return;
    for (final t in threads) {
      final id = _i(t['id']);
      if (t['type'] == 'direct' && id != null && (_i(_m(t['with'])['id']) == pid || threadName(t, myName) == name)) return _open(id, name);
    }
    try {
      final r = await widget.client.post('/web/chat/conversation/create', {'type': 'direct', 'user_ids': [pid]});
      final d = _m(_m(r)['data']);
      final id = _i(_m(d['conversation'])['id'] ?? d['conversation_id'] ?? d['id']);
      await _load();
      if (mounted && id != null) await _open(id, name);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _pickPerson() => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => SizedBox(
          height: MediaQuery.of(ctx).size.height * .7,
          child: ListView(children: [
            const Padding(padding: EdgeInsets.fromLTRB(20, 16, 20, 8), child: Text('Message someone', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
            for (final p in people)
              if (_i(p['id']) != myId)
                ListTile(
                  leading: Avatar('${p['name'] ?? ''}', size: 38),
                  title: Text('${p['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  trailing: p['online'] == true ? const Text('Online') : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    _start(p);
                  },
                ),
          ]),
        ),
      );

  Future<void> _newGroup() async {
    if (await webForm(context, widget.client, 'New group', '/web/chat/conversation/create', const [
      Field('name', 'Group name', required: true),
      Field('user_ids', 'Members', kind: Kind.many, lookup: 'users', required: true),
    ], fixed: const {'type': 'group'})) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: topBar(context, 'Team Chat', actions: [IconButton(tooltip: 'New group', icon: const Icon(Icons.group_add_outlined), onPressed: _newGroup)]),
        floatingActionButton: loaded ? Padding(padding: const EdgeInsets.only(bottom: 90), child: FloatingActionButton.extended(onPressed: _pickPerson, icon: const Icon(Icons.edit_outlined), label: const Text('New message'))) : null,
        body: RefreshIndicator(
          color: brand,
          onRefresh: _load,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 180), children: [
            if (error != null) Padding(padding: const EdgeInsets.all(16), child: Text(error!)) else if (!loaded) const LinearProgressIndicator(color: brand),
            if (loaded && threads.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No conversations yet.')),
            for (final t in threads)
              Card(
                child: ListTile(
                  leading: Avatar(threadName(t, myName), size: 40),
                  title: Text(threadName(t, myName), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(_when(t['last_message_at'])),
                  trailing: (_i(t['unread_count']) ?? 0) > 0 ? Badge(label: Text('${t['unread_count']}')) : null,
                  onTap: () {
                    final id = _i(t['id']);
                    if (id != null) _open(id, threadName(t, myName));
                  },
                ),
              ),
          ]),
        ),
      );
}

class ConversationScreen extends StatefulWidget {
  final ApiClient client;
  final int id;
  final String name;
  final int? myId;
  const ConversationScreen(this.client, this.id, this.name, this.myId, {super.key});
  @override
  State<ConversationScreen> createState() => _ConversationState();
}

class _ConversationState extends State<ConversationScreen> {
  final input = TextEditingController();
  List<ChatMessage>? messages;
  String? error;
  bool sending = false;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 6), (_) => _load());
  }

  @override
  void dispose() {
    timer?.cancel();
    input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await widget.client.get('/web/chat/${widget.id}');
      if (mounted) setState(() { messages = messagesFrom(r, widget.myId); error = null; });
    } on ApiException catch (e) {
      if (mounted && messages == null) setState(() => error = e.message);
    }
  }

  Future<void> _send() async {
    final text = input.text.trim();
    if (text.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      await widget.client.post('/web/chat/${widget.id}', {'body': text});
      input.clear();
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Not sent: ${e.message}')));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _attach() async {
    final picked = await pickUpload();
    if (picked == null || !mounted) return;
    if (!await confirm(context, 'Send "${picked.name}" to ${widget.name}?', yes: 'Send')) return;
    setState(() => sending = true);
    try {
      await widget.client.upload('/web/chat/${widget.id}', const {}, {'attachment': picked});
      await _load();
    } on ApiException catch (e) {
      if (mounted) say(context, 'Not sent: ${e.message}');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _message(ChatMessage m) async {
    final pick = await pickOne(context, 'Message', {
      for (final e in const ['👍', '❤️', '😂', '😮', '😢', '🎉']) e: e,
      if (m.mine) 'edit': 'Edit',
      if (m.mine) 'delete': 'Delete',
    });
    if (pick == null || !mounted) return;
    final base = '/web/chat/message/${m.id}';
    if (pick == 'delete') {
      if (await confirm(context, 'Delete this message?', yes: 'Delete') && mounted) await send(context, () => widget.client.delete(base));
    } else if (pick == 'edit') {
      final text = await askText(context, 'New text', required: true);
      if (text != null && mounted) await send(context, () => widget.client.put(base, {'body': text}));
    } else {
      await send(context, () => widget.client.post('$base/react', {'emoji': pick}));
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = messages;
    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(backgroundColor: paper, title: Text(widget.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18))),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: error != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!)))
                : l == null
                    ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(color: brand))
                    : l.isEmpty
                        ? const Center(child: Text('No messages yet. Say hello.'))
                        : ListView.builder(
                            reverse: true,
                            padding: const EdgeInsets.all(12),
                            itemCount: l.length,
                            itemBuilder: (_, i) {
                              final m = l[l.length - 1 - i];
                              return GestureDetector(
                                onLongPress: () => _message(m),
                                child: Align(
                                alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
                                child: Container(
                                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
                                  margin: const EdgeInsets.symmetric(vertical: 3),
                                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                                  decoration: BoxDecoration(color: m.mine ? butter : card, borderRadius: BorderRadius.circular(16), border: Border.all(color: hair)),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                    if (!m.mine && m.sender.isNotEmpty) Text(m.sender, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                                    Text(m.text, style: const TextStyle(fontSize: 15)),
                                    Text(m.time, style: const TextStyle(fontSize: 10.5, color: Colors.black45)),
                                  ]),
                                ),
                              ));
                            },
                          ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: Row(children: [
              IconButton(tooltip: 'Attach a file', onPressed: sending ? null : _attach, icon: const Icon(Icons.attach_file)),
              Expanded(child: TextField(controller: input, minLines: 1, maxLines: 4, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Message'))),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: sending ? null : _send, icon: const Icon(Icons.send_rounded)),
            ]),
          ),
        ]),
      ),
    );
  }
}
