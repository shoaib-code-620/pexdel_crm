// What chat needs to read out of plain message text and the website's answers: replies, mentions,
// reactions, typing and who is in a conversation. The server only stores text, so replies are quoted in it.

typedef Reaction = ({int count, bool mine});

Map _m(dynamic v) => v is Map ? v : const {};
int? _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

/// A reply, written so it also reads well on the website.
String quoted(String who, String original, String reply) {
  var line = parseQuote(original).$2.replaceAll('\n', ' ').trim();
  if (line.length > 80) line = '${line.substring(0, 80)}…';
  return '> $who: $line\n$reply';
}

(String?, String) parseQuote(String text) {
  final cut = text.indexOf('\n');
  if (!text.startsWith('> ') || cut < 0) return (null, text);
  return (text.substring(2, cut).trim(), text.substring(cut + 1));
}

/// The name being typed after an @ at the end of the box, or null.
String? mentionBeingTyped(String text) => RegExp(r'(?:^|\s)@([^\s@]*)$').firstMatch(text)?.group(1);

String withMention(String text, String name) => '${text.substring(0, text.lastIndexOf('@'))}@$name ';

bool mentions(String text, String name) => name.isNotEmpty && text.toLowerCase().contains('@${name.toLowerCase()}');

/// The text cut up so that "@Name" of a member can be drawn differently.
List<(String, bool)> mentionParts(String text, List<String> names) {
  final known = [for (final n in names) if (n.isNotEmpty) RegExp.escape(n)]..sort((a, b) => b.length.compareTo(a.length));
  if (known.isEmpty) return [(text, false)];
  final out = <(String, bool)>[];
  var from = 0;
  for (final m in RegExp('@(?:${known.join('|')})', caseSensitive: false).allMatches(text)) {
    if (m.start > from) out.add((text.substring(from, m.start), false));
    out.add((m[0]!, true));
    from = m.end;
  }
  if (from < text.length) out.add((text.substring(from), false));
  return out;
}

/// Reactions, whether the website lists each one, groups them by emoji, or only counts them.
Map<String, Reaction> reactionsFrom(dynamic v, int? myId) {
  final out = <String, Reaction>{};
  void add(String emoji, int count, bool mine) {
    if (emoji.isEmpty || count <= 0) return;
    final was = out[emoji];
    out[emoji] = (count: (was?.count ?? 0) + count, mine: mine || (was?.mine ?? false));
  }

  bool me(dynamic u) => myId != null && (_i(u) == myId || _i(_m(u)['id']) == myId || _i(_m(u)['user_id']) == myId);
  void one(String emoji, dynamic r) {
    if (r is num) return add(emoji, r.toInt(), false);
    if (r is List) return add(emoji, r.length, r.any(me));
    final m = _m(r);
    final users = m['users'] ?? m['user_ids'];
    final count = _i(m['count']) ?? (users is List ? users.length : 1);
    add(emoji.isEmpty ? '${m['emoji'] ?? ''}' : emoji, count, m['mine'] == true || m['reacted'] == true || me(m['user_id'] ?? m['user']) || (users is List && users.any(me)));
  }

  if (v is List) {
    for (final r in v) {
      one('', r);
    }
  } else if (v is Map) {
    v.forEach((k, r) => one('$k', r));
  }
  return out;
}

List<String> typingFrom(dynamic response, int? myId) {
  dynamic d = _m(response)['data'] ?? response;
  final t = _m(d)['typing'];
  if (t is! List) return const [];
  return [
    for (final e in t)
      if (e is String) e else if (e is Map && (myId == null || _i(e['id'] ?? e['user_id']) != myId) && '${e['name'] ?? ''}'.isNotEmpty) '${e['name']}',
  ];
}

/// Who else is in a conversation.
List<String> memberNames(Map thread, List<Map> people, int? myId) =>
    [for (final id in memberIds(thread, people, myId)) for (final p in people) if (_i(p['id']) == id) '${p['name'] ?? ''}'];

List<int> memberIds(Map thread, List<Map> people, int? myId) {
  final other = _i(_m(thread['with'])['id']);
  if (thread['type'] != 'group' && other != null) return [other];
  final listed = thread['members'] ?? thread['member_ids'] ?? thread['user_ids'];
  var ids = [if (listed is List) for (final e in listed) ?_i(e is Map ? e['id'] ?? e['user_id'] : e)];
  if (ids.isEmpty) {
    final names = '${thread['member_names'] ?? thread['name'] ?? ''}'.split(',').map((n) => n.trim()).toSet();
    ids = [for (final p in people) if (names.contains('${p['name']}')) ?_i(p['id'])];
  }
  return [for (final id in ids) if (id != myId) id];
}

List<Map> pinnedFirst(List<Map> threads) {
  bool pinned(Map t) => t['pinned'] == true || t['is_pinned'] == true;
  return [...threads.where(pinned), ...threads.where((t) => !pinned(t))];
}

/// The message that announces a call. The link also works for someone on the website.
String callMessage(int meeting, bool video, [String site = 'https://systematicitsolutions.com/crm']) =>
    '${video ? '📹 Video' : '📞 Voice'} call. Join: $site/admin/tasks/meetings/$meeting';

({int id, bool video})? callIn(String text) {
  final m = RegExp(r'^(📹 Video|📞 Voice) call\. Join: \S*meetings/(\d+)').firstMatch(text);
  return m == null ? null : (id: int.parse(m[2]!), video: m[1]!.startsWith('📹'));
}

/// Who is calling, from the title of a meeting started as a call.
({String from, bool video})? ringFrom(String title) {
  final m = RegExp(r'^(Video|Voice) call · (.+)$').firstMatch(title);
  return m == null ? null : (from: m[2]!, video: m[1] == 'Video');
}
