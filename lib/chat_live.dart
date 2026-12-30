// Team chat on the website's own chat endpoints.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'actions.dart';
import 'api/api_client.dart';
import 'call_log.dart';
import 'calls.dart';
import 'chat_text.dart';
import 'swipe_reply.dart';
import 'theme.dart';
import 'web_forms.dart';

Map _m(dynamic v) => v is Map ? v : const {};
List _l(dynamic v) => v is List ? v : v is Map && v['data'] is List ? v['data'] as List : const [];
int? _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

class ChatMessage {
  final int id;
  final String text, sender, time;
  final bool mine, edited, deleted;
  final Map<String, Reaction> reactions;
  final String? link; // where its file is, when the website gives a full address
  const ChatMessage(this.id, this.text, this.sender, this.time, this.mine, {this.edited = false, this.deleted = false, this.reactions = const {}, this.link});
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
    final gone = m['deleted'] == true || m['deleted_at'] != null || m['is_deleted'] == true;
    if (gone) text = 'Message deleted';
    if (text.isEmpty) text = m['task_id'] != null ? 'Task (open on the website)' : 'Message (open on the website)';
    final mine = m['is_mine'] == true || m['mine'] == true || (myId != null && from == myId);
    out.add(ChatMessage(id, text, '${who['name'] ?? m['sender_name'] ?? m['user_name'] ?? m['name'] ?? ''}', _when(m['created_at'] ?? m['time']), mine,
        deleted: gone,
        edited: !gone && (m['edited'] == true || m['is_edited'] == true || m['edited_at'] != null),
        reactions: gone ? const {} : reactionsFrom(m['reactions'], myId),
        link: !gone && '$file'.startsWith('http') ? '$file' : null));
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
  String find = '';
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
    final thread = threads.where((t) => _i(t['id']) == id).firstOrNull ?? const {};
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ConversationScreen(widget.client, id, name, myId,
                myName: myName, everyone: [for (final p in people) if (_i(p['id']) != null && _i(p['id']) != myId) (id: _i(p['id'])!, name: '${p['name'] ?? ''}')], group: thread['type'] == 'group', memberIds: memberIds(thread, people, myId), members: memberNames(thread, people, myId), others: [for (final t in threads) if (_i(t['id']) != id) (id: _i(t['id']) ?? 0, name: threadName(t, myName))])));
    _load();
  }

  Future<void> _options(Map t) async {
    final id = _i(t['id']);
    if (id == null) return;
    final pinned = t['pinned'] == true || t['is_pinned'] == true;
    final pick = await pickOne(context, threadName(t, myName), {
      'pin': pinned ? 'Unpin' : 'Pin to the top',
      if (t['type'] == 'group') 'leave': 'Leave group',
      'delete': 'Delete conversation',
    });
    if (pick == null || !mounted) return;
    final base = '/web/chat/conversation/$id';
    if (pick == 'pin') {
      await send(context, () => widget.client.post('$base/pin'));
    } else if (pick == 'leave') {
      if (await confirm(context, 'Leave this group?', yes: 'Leave') && mounted) await send(context, () => widget.client.post('$base/leave'));
    } else if (await confirm(context, 'Delete this conversation? This cannot be undone.', yes: 'Delete') && mounted) {
      await send(context, () => widget.client.delete(base));
    }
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

  /// The picture, with a green dot when the other person is online.
  Widget _face(Map t) {
    final other = _m(t['with']);
    final online = t['type'] != 'group' && (other['online'] == true || people.any((p) => p['online'] == true && _i(p['id']) == _i(other['id'])));
    return Stack(clipBehavior: Clip.none, children: [
      Avatar(threadName(t, myName), size: 40),
      if (online) Positioned(right: -1, bottom: -1, child: Container(width: 12, height: 12, decoration: BoxDecoration(color: Colors.green, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)))),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: topBar(context, 'Team Chat', actions: [
          IconButton(tooltip: 'Call history', icon: const Icon(Icons.history), onPressed: () {
            CallLog.owner = '$myId';
            Navigator.push(context, MaterialPageRoute(builder: (_) => CallHistory(onJoin: (c) => openCall(context, widget.client, c.meeting, video: c.video, name: c.who))));
          }),
          IconButton(tooltip: 'New group', icon: const Icon(Icons.group_add_outlined), onPressed: _newGroup)]),
        floatingActionButton: loaded ? Padding(padding: const EdgeInsets.only(bottom: 90), child: FloatingActionButton.extended(onPressed: _pickPerson, icon: const Icon(Icons.edit_outlined), label: const Text('New message'))) : null,
        body: RefreshIndicator(
          color: brand,
          onRefresh: _load,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 180), children: [
            if (error != null) Padding(padding: const EdgeInsets.all(16), child: Text(error!)) else if (!loaded) const LinearProgressIndicator(color: brand),
            if (loaded && threads.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No conversations yet.')),
            if (loaded && threads.length > 5)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: TextField(onChanged: (v) => setState(() => find = v.trim().toLowerCase()), decoration: const InputDecoration(hintText: 'Search chats', prefixIcon: Icon(Icons.search)))),
            for (final t in pinnedFirst(threads).where((t) => threadName(t, myName).toLowerCase().contains(find)))
              Card(
                child: ListTile(
                  leading: _face(t),
                  title: Text(threadName(t, myName), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text([if (t['pinned'] == true || t['is_pinned'] == true) '📌 Pinned', _when(t['last_message_at'])].where((v) => v.isNotEmpty).join(' · ')),
                  onLongPress: () => _options(t),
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
  final String name, myName;
  final int? myId;
  final bool group;
  final List<int> memberIds;
  final List<String> members;
  final List<({int id, String name})> others; // where a message can be forwarded
  final List<({int id, String name})> everyone; // who can be added to a call
  const ConversationScreen(this.client, this.id, this.name, this.myId, {this.myName = '', this.group = false, this.memberIds = const [], this.members = const [], this.others = const [], this.everyone = const [], super.key});
  @override
  State<ConversationScreen> createState() => _ConversationState();
}

class _ConversationState extends State<ConversationScreen> {
  final input = TextEditingController();
  final search = TextEditingController();
  final inputFocus = FocusNode();
  List<ChatMessage>? messages;
  List<String> typing = const [];
  ChatMessage? replying;
  String? error;
  bool sending = false, searching = false, calling = false;
  int limit = 50;
  DateTime typed = DateTime(2000);
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) _load();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    input.dispose();
    search.dispose();
    inputFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await widget.client.get('/web/chat/${widget.id}', query: {'limit': '$limit'});
      if (mounted) setState(() { messages = messagesFrom(r, widget.myId); typing = typingFrom(r, widget.myId); error = null; });
    } on ApiException catch (e) {
      if (mounted && messages == null) setState(() => error = e.message);
    }
  }

  void _typing(String text) {
    setState(() {}); // the @ suggestions follow what is typed
    if (text.isEmpty || DateTime.now().difference(typed).inSeconds < 3) return;
    typed = DateTime.now();
    widget.client.post('/web/chat/typing/${widget.id}').catchError((_) => null);
  }

  Future<bool> _post(int conversation, String body) async {
    try {
      await widget.client.post('/web/chat/$conversation', {'body': body});
      return true;
    } on ApiException catch (e) {
      if (mounted) say(context, 'Not sent: ${e.message}');
      return false;
    }
  }

  Future<void> _send() async {
    final text = input.text.trim();
    if (text.isEmpty || sending) return;
    setState(() => sending = true);
    final reply = replying;
    if (await _post(widget.id, reply == null ? text : quoted(reply.sender.isEmpty ? (reply.mine ? widget.myName : widget.name) : reply.sender, reply.text, text))) {
      input.clear();
      replying = null;
      await _load();
    }
    if (mounted) setState(() => sending = false);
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

  /// Opens a meeting for this chat, tells the chat, and walks in.
  Future<void> _call(bool video) async {
    if (calling) return;
    if (widget.everyone.isEmpty) return say(context, 'Nobody to call was found.');
    // the people in this chat are ticked; anyone else can be added
    final chosen = await pickPeople(context, widget.everyone, ticked: widget.memberIds.toSet(), title: '${video ? 'Video' : 'Voice'} call', yes: 'Call');
    if (chosen == null || !mounted) return;
    setState(() => calling = true);
    try {
      final id = await startCall(widget.client, video: video, people: [for (final p in chosen) p.id], from: widget.myName);
      if (id == null) {
        if (mounted) say(context, 'The call could not be started.');
        return;
      }
      await _post(widget.id, callMessage(id, video));
      CallLog.owner = '${widget.myId}';
      await CallLog.add(CallRecord(id, chosen.map((p) => p.name).join(', '), 'out', video, DateTime.now()));
      if (mounted) await openCall(context, widget.client, id, video: video, name: chosen.map((p) => p.name).join(', '));
      await _load();
    } on ApiException catch (e) {
      if (mounted) say(context, 'No call: ${e.message}');
    } finally {
      if (mounted) setState(() => calling = false);
    }
  }

  void _reply(ChatMessage m) {
    setState(() => replying = m);
    inputFocus.requestFocus();
  }

  Future<void> _message(ChatMessage m) async {
    if (m.deleted) return;
    final base = '/web/chat/message/${m.id}';
    final pick = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (final e in const ['👍', '❤️', '😂', '😮', '😢', '🎉']) InkWell(onTap: () => Navigator.pop(ctx, e), borderRadius: BorderRadius.circular(20), child: Padding(padding: const EdgeInsets.all(8), child: Text(e, style: const TextStyle(fontSize: 26)))),
            ]),
            for (final a in [
              ('reply', Icons.reply, 'Reply'),
              ('copy', Icons.copy, 'Copy'),
              if (widget.others.isNotEmpty) ('forward', Icons.forward, 'Forward'),
              if (m.mine) ('edit', Icons.edit_outlined, 'Edit'),
              if (m.mine) ('delete', Icons.delete_outline, 'Delete'),
            ])
              ListTile(leading: Icon(a.$2), title: Text(a.$3), onTap: () => Navigator.pop(ctx, a.$1)),
          ]),
        ),
      ),
    );
    if (pick == null || !mounted) return;
    final (_, body) = parseQuote(m.text);
    switch (pick) {
      case 'reply':
        _reply(m);
        return;
      case 'copy':
        await Clipboard.setData(ClipboardData(text: body));
        if (mounted) say(context, 'Copied');
        return;
      case 'forward':
        final to = await pickOne(context, 'Forward to', {for (final o in widget.others) '${o.id}': o.name});
        if (to != null && await _post(int.parse(to), '↪ Forwarded\n$body') && mounted) say(context, 'Forwarded');
        return;
      case 'delete':
        if (await confirm(context, 'Delete this message?', yes: 'Delete') && mounted) await send(context, () => widget.client.delete(base));
      case 'edit':
        final text = await askText(context, 'New text', required: true);
        if (text != null && mounted) await send(context, () => widget.client.put(base, {'body': text}));
      default:
        await send(context, () => widget.client.post('$base/react', {'emoji': pick}));
    }
    await _load();
  }

  Widget _bubble(ChatMessage m) {
    final (quote, body) = parseQuote(m.text);
    final call = callIn(body);
    return SwipeToReply(
      key: ValueKey(m.id),
      onReply: () {
        if (!m.deleted) _reply(m);
      },
      child: GestureDetector(
      onLongPress: () => _message(m),
      child: Align(
        alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Column(crossAxisAlignment: m.mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
          Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
            margin: const EdgeInsets.only(top: 3),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            decoration: BoxDecoration(color: m.mine ? butter : card, borderRadius: BorderRadius.circular(16), border: Border.all(color: mentions(body, widget.myName) && !m.mine ? brand : hair)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (!m.mine && m.sender.isNotEmpty) Text(m.sender, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
              if (quote != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
                  decoration: const BoxDecoration(border: Border(left: BorderSide(color: brand, width: 3))),
                  child: Text(quote, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Colors.black54)),
                ),
              if (call != null)
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [Icon(call.video ? Icons.videocam : Icons.call, size: 18), const SizedBox(width: 6), Text(call.video ? 'Video call' : 'Voice call', style: const TextStyle(fontWeight: FontWeight.w700))]),
                  TextButton(onPressed: () => openCall(context, widget.client, call.id, video: call.video, name: widget.name), child: const Text('Join call')),
                ])
              else
                Text.rich(TextSpan(children: [for (final part in mentionParts(body, [...widget.members, widget.myName])) TextSpan(text: part.$1, style: part.$2 ? const TextStyle(color: brand, fontWeight: FontWeight.w800) : null)]), style: const TextStyle(fontSize: 15)),
              if (m.link != null) TextButton.icon(onPressed: () => launchUrl(Uri.parse(m.link!), mode: LaunchMode.externalApplication).catchError((_) => false), icon: const Icon(Icons.open_in_new, size: 16), label: const Text('Open file')),
              Text(m.edited ? '${m.time} · edited' : m.time, style: const TextStyle(fontSize: 10.5, color: Colors.black45)),
            ]),
          ),
          if (m.reactions.isNotEmpty)
            Wrap(spacing: 4, children: [
              for (final r in m.reactions.entries)
                InkWell(
                  onTap: () async {
                    await send(context, () => widget.client.post('/web/chat/message/${m.id}/react', {'emoji': r.key}));
                    await _load();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: r.value.mine ? butter : card, borderRadius: BorderRadius.circular(20), border: Border.all(color: hair)),
                    child: Text('${r.key} ${r.value.count}', style: const TextStyle(fontSize: 12)),
                  ),
                ),
            ]),
        ]),
      ),
    ));
  }

  Widget _composer() {
    final at = mentionBeingTyped(input.text);
    final suggestions = at == null ? const <String>[] : [for (final n in widget.members) if (n.toLowerCase().startsWith(at.toLowerCase())) n];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (typing.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Align(alignment: Alignment.centerLeft, child: Text('${typing.join(', ')} ${typing.length == 1 ? 'is' : 'are'} typing…', style: const TextStyle(fontSize: 12, color: Colors.black54)))),
      if (suggestions.isNotEmpty)
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final n in suggestions)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  label: Text('@$n'),
                  onPressed: () {
                    final text = withMention(input.text, n);
                    input.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
                    setState(() {});
                  },
                ),
              ),
          ]),
        ),
      if (replying != null)
        ListTile(
          dense: true,
          leading: const Icon(Icons.reply),
          title: Text(replying!.mine ? 'Replying to yourself' : 'Replying to ${replying!.sender.isEmpty ? widget.name : replying!.sender}', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(parseQuote(replying!.text).$2, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(tooltip: 'Cancel reply', icon: const Icon(Icons.close), onPressed: () => setState(() => replying = null)),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: Row(children: [
          IconButton(tooltip: 'Attach a file', onPressed: sending ? null : _attach, icon: const Icon(Icons.attach_file)),
          Expanded(child: TextField(controller: input, focusNode: inputFocus, onChanged: _typing, minLines: 1, maxLines: 4, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Message'))),
          const SizedBox(width: 8),
          IconButton.filled(tooltip: 'Send', onPressed: sending ? null : _send, icon: const Icon(Icons.send_rounded)),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final find = search.text.trim().toLowerCase();
    final l = messages == null || find.isEmpty ? messages : [for (final m in messages!) if (m.text.toLowerCase().contains(find)) m];
    final more = find.isEmpty && (messages?.length ?? 0) >= limit;
    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(
        backgroundColor: paper,
        titleSpacing: 0,
        title: searching
            ? TextField(controller: search, autofocus: true, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Search this chat'))
            : InkWell(
                onTap: widget.group ? () => pickOne(context, 'Members', {for (final n in [...widget.members, if (widget.myName.isNotEmpty) widget.myName]) n: n}) : null,
                child: Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
              ),
        actions: [
          if (!searching) IconButton(tooltip: 'Voice call', onPressed: calling ? null : () => _call(false), icon: const Icon(Icons.call_outlined)),
          if (!searching) IconButton(tooltip: 'Video call', onPressed: calling ? null : () => _call(true), icon: const Icon(Icons.videocam_outlined)),
          IconButton(tooltip: searching ? 'Close search' : 'Search', onPressed: () => setState(() { searching = !searching; search.clear(); }), icon: Icon(searching ? Icons.close : Icons.search)),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: error != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!)))
                : l == null
                    ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(color: brand))
                    : l.isEmpty
                        ? Center(child: Text(find.isEmpty ? 'No messages yet. Say hello.' : 'Nothing found.'))
                        : ListView.builder(
                            reverse: true,
                            padding: const EdgeInsets.all(12),
                            itemCount: l.length + (more ? 1 : 0),
                            itemBuilder: (_, i) => i == l.length
                                ? TextButton(onPressed: () { limit += 50; _load(); }, child: const Text('Load earlier messages'))
                                : _bubble(l[l.length - 1 - i]),
                          ),
          ),
          _composer(),
        ]),
      ),
    );
  }
}
