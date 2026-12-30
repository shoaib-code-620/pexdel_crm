// The record of calls made and received on this phone, and the list to pick who to call.
// The server keeps no call history, so this one stays on the phone, separately for each person.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme.dart';

class CallRecord {
  final int meeting;
  final String who, way; // way: out, in, missed, declined
  final bool video;
  final DateTime at;
  const CallRecord(this.meeting, this.who, this.way, this.video, this.at);
  Map<String, dynamic> toJson() => {'meeting': meeting, 'who': who, 'way': way, 'video': video, 'at': at.toIso8601String()};
  static CallRecord? from(dynamic j) {
    if (j is! Map) return null;
    final at = DateTime.tryParse('${j['at']}');
    return at == null || j['meeting'] is! int ? null : CallRecord(j['meeting'] as int, '${j['who']}', '${j['way']}', j['video'] == true, at);
  }
}

class CallLog {
  /// Whose record this is.
  static String owner = '';
  static String get _key => 'calls.$owner';

  static Future<List<CallRecord>> all() async {
    final stored = (await SharedPreferences.getInstance()).getStringList(_key) ?? const [];
    return [for (final s in stored) ?CallRecord.from(jsonDecode(s))];
  }

  static Future<void> add(CallRecord r) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_key, <String>[jsonEncode(r.toJson()), ...?p.getStringList(_key)].take(200).toList());
  }

  static Future<void> clear() async => (await SharedPreferences.getInstance()).remove(_key);
}

/// Tick who should be in it. Null when closed without choosing.
Future<List<({int id, String name})>?> pickPeople(BuildContext context, List<({int id, String name})> people, {Set<int> ticked = const {}, required String title, required String yes}) {
  final chosen = {...ticked};
  var find = '';
  return showModalBottomSheet<List<({int id, String name})>>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, set) => SizedBox(
        height: MediaQuery.of(sheet).size.height * .75,
        child: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 8), child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TextField(onChanged: (v) => set(() => find = v.trim().toLowerCase()), decoration: const InputDecoration(hintText: 'Search people', prefixIcon: Icon(Icons.search)))),
          Expanded(
            child: ListView(children: [
              for (final p in people.where((p) => p.name.toLowerCase().contains(find)))
                CheckboxListTile(value: chosen.contains(p.id), title: Text(p.name), secondary: Avatar(p.name, size: 36), onChanged: (v) => set(() => v == true ? chosen.add(p.id) : chosen.remove(p.id))),
            ]),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: chosen.isEmpty ? null : () => Navigator.pop(sheet, [for (final p in people) if (chosen.contains(p.id)) p]), child: Text(chosen.isEmpty ? 'Choose someone' : '$yes (${chosen.length})')),
              ),
            ),
          ),
        ]),
      ),
    ),
  );
}

class CallHistory extends StatefulWidget {
  final void Function(CallRecord) onJoin;
  const CallHistory({required this.onJoin, super.key});
  @override
  State<CallHistory> createState() => _HistoryState();
}

class _HistoryState extends State<CallHistory> {
  List<CallRecord>? calls;

  @override
  void initState() {
    super.initState();
    CallLog.all().then((c) {
      if (mounted) setState(() => calls = c);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Calls', style: TextStyle(fontWeight: FontWeight.w800)), actions: [
          if (calls?.isNotEmpty ?? false)
            IconButton(
              tooltip: 'Clear history',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: const Text('Clear the call history on this phone?'),
                    actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Keep')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Clear'))],
                  ),
                );
                if (yes != true) return;
                await CallLog.clear();
                if (mounted) setState(() => calls = const []);
              },
            ),
        ]),
        body: SafeArea(
          child: calls == null
              ? const SizedBox.shrink()
              : calls!.isEmpty
                  ? const Center(child: Text('No calls yet.'))
                  : ListView(padding: const EdgeInsets.all(16), children: [
                      for (final c in calls!)
                        Card(
                          child: ListTile(
                            leading: Icon(c.way == 'out' ? Icons.call_made : c.way == 'in' ? Icons.call_received : Icons.call_missed, color: c.way == 'missed' || c.way == 'declined' ? Colors.red : Colors.green),
                            title: Text(c.who, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${const {'out': 'You called', 'in': 'Answered', 'missed': 'Missed', 'declined': 'Declined'}[c.way] ?? c.way} · ${c.video ? 'video' : 'voice'} · ${DateFormat('d MMM, h:mm a').format(c.at)}'),
                            trailing: IconButton(tooltip: 'Open the call', icon: Icon(c.video ? Icons.videocam_outlined : Icons.call_outlined), onPressed: () => widget.onJoin(c)),
                          ),
                        ),
                    ]),
        ),
      );
}
