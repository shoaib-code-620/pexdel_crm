// Calls between people in chat. A call is a CRM meeting: the caller opens one and invites, and the other
// person's app rings when it sees it. It can only ring while the app is open; there is no push yet.
import 'dart:async';
import 'package:flutter/material.dart';
import 'api/api_client.dart';
import 'call_host.dart';
import 'call_log.dart';
import 'chat_text.dart';
import 'meetings_screen.dart';
import 'reminders.dart';
import 'ring.dart';
import 'store.dart';
import 'theme.dart';

const _meetings = '/web/admin/tasks/meetings';

/// Calls I started or have already been rung for.
final _seen = <int>{};

Map _m(dynamic v) => v is Map ? v : const {};

Future<int?> _myNumber(ApiClient client) async {
  final me = _m(_m(_m(await client.get('/web/chat'))['data'])['me'])['id'];
  return me is num ? me.toInt() : int.tryParse('$me');
}

Future<List<int>> _pulse(ApiClient client) async => meetingIds(await client.get('$_meetings/pulse'));

/// Every meeting number the website mentions to this person.
Future<Set<int>> _all(ApiClient client) async {
  final ids = (await _pulse(client)).toSet();
  try {
    ids.addAll(meetingIds(await client.get('/web/admin/tasks', query: {'view': 'meetings'})));
  } on ApiException catch (_) {
    // not everybody has the meetings page
  }
  return ids;
}

/// Which of these is the call just made: a new one first, and only one that really carries its title and can be opened.
Future<int?> pickMeeting(Iterable<int> found, Set<int> before, String title, Future<Map> Function(int) read) async {
  int newest(int a, int b) => b.compareTo(a);
  final fresh = found.where((id) => !before.contains(id)).toList()..sort(newest);
  final old = found.where(before.contains).toList()..sort(newest);
  for (final id in [...fresh, ...old.take(5)]) {
    try {
      final d = await read(id);
      final meeting = _m(d['meeting']);
      final status = '${meeting['status'] ?? d['status'] ?? ''}';
      if ('${meeting['title'] ?? d['title'] ?? ''}' == title && !const ['ended', 'cancelled', 'lapsed'].contains(status)) return id;
    } on ApiException catch (_) {
      // one that is not open to this person
    }
  }
  return null;
}

/// Opens a meeting for a call and returns its number.
Future<int?> startCall(ApiClient client, {required bool video, required List<int> people, required String from}) async {
  final title = '${video ? 'Video' : 'Voice'} call · ${from.isEmpty ? 'A colleague' : from}';
  final before = await _all(client);
  final answer = await client.post(_meetings, {'title': title, 'people': people});
  final id = await pickMeeting({...meetingIds(answer), ...await _all(client)}, before, title, (id) async => _m(_m(await client.get('$_meetings/$id'))['data']));
  if (id != null) _seen.add(id);
  return id;
}

void openCall(ApiClient client, int id, {required bool video, String name = ''}) {
  _seen.add(id);
  Calls.open(client, Future.value(id), video: video, name: name);
}

/// Watches for somebody calling while the app is open.
class CallWatcher extends StatefulWidget {
  final AppStore store;
  final GlobalKey<NavigatorState> navigator;
  final Widget child;
  const CallWatcher({required this.store, required this.navigator, required this.child, super.key});
  @override
  State<CallWatcher> createState() => _CallWatcherState();
}

class _CallWatcherState extends State<CallWatcher> {
  Timer? timer;
  bool busy = false;
  Object? user; // whose calls have been read; the ones already there when they sign in do not ring

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 4), (_) => _look());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _look() async {
    final client = widget.store.me == null ? null : widget.store.client;
    if (client == null) return Calls.close(); // signed out
    if (busy) return;
    busy = true;
    try {
      final pulse = await client.get('$_meetings/pulse');
      final ids = meetingIds(pulse)..sort((a, b) => b.compareTo(a));
      final me = widget.store.me!.id;
      debugPrint('ring: pulse ids=$ids answer=${'$pulse'.length > 700 ? '$pulse'.substring(0, 700) : pulse}');
      if (user != me) {
        user = me;
        // old meetings do not ring, but a call being made while the app was opening does
        _seen.addAll(ids.skip(3));
      }
      for (final id in ids.where((id) => !_seen.contains(id))) {
        _seen.add(id);
        if (Calls.current.value != null) continue; // already on a call
        final d = _m(_m(await client.get('$_meetings/$id'))['data']);
        final meeting = _m(d['meeting']);
        final ring = ringFrom('${meeting['title'] ?? d['title'] ?? ''}');
        final status = '${meeting['status'] ?? d['status'] ?? ''}';
        final mine = '${_m(d['me'])['state'] ?? ''}';
        debugPrint('ring: meeting $id title=${meeting['title'] ?? d['title']} status=$status me=$mine keys=${d.keys.toList()}');
        if (const ['joined', 'left', 'declined'].contains(mine)) continue;
        if (ring == null || ring.from == widget.store.me?.name || const ['ended', 'cancelled', 'lapsed'].contains(status)) continue;
        final navigator = widget.navigator.currentState;
        if (navigator == null) return;
        // the history is kept under the same number the chat screen knows this person by
        CallLog.owner = '${await _myNumber(client)}';
        navigator.push(MaterialPageRoute(builder: (_) => IncomingCall(client, id, ring.from, video: ring.video)));
        break;
      }
    } catch (e) {
      debugPrint('ring: $e'); // try again on the next round
    } finally {
      busy = false;
    }
  }

  @override
  Widget build(BuildContext context) => CallHost(navigator: widget.navigator, child: widget.child);
}

class IncomingCall extends StatefulWidget {
  final ApiClient client;
  final int id;
  final String from;
  final bool video;
  const IncomingCall(this.client, this.id, this.from, {required this.video, super.key});
  @override
  State<IncomingCall> createState() => _IncomingState();
}

class _IncomingState extends State<IncomingCall> {
  Timer? buzz;
  int rings = 0;

  @override
  void initState() {
    super.initState();
    Ring.incoming();
    // only when the app is out of sight does it need a notification to be found
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      Reminders.show('${widget.video ? 'Video' : 'Voice'} call', '${widget.from} is calling').catchError((_) {});
    }
    buzz = Timer.periodic(const Duration(seconds: 2), (_) async {
      // ring for 40 seconds, or until the caller gives up
      if (++rings >= 20 || (rings.isEven && await _over())) {
        if (noted || !mounted) return;
        _note('missed');
        Navigator.maybePop(context);
      }
    });
  }

  Future<bool> _over() async {
    try {
      final d = _m(_m(await widget.client.get('$_meetings/${widget.id}'))['data']);
      return const ['ended', 'cancelled', 'lapsed'].contains('${_m(d['meeting'])['status'] ?? d['status'] ?? ''}');
    } on ApiException catch (e) {
      return e.status == 403 || e.status == 404;
    }
  }

  bool noted = false;
  void _note(String way) {
    if (noted) return;
    noted = true;
    buzz?.cancel();
    Ring.stop();
    CallLog.add(CallRecord(widget.id, widget.from, way, widget.video, DateTime.now()));
  }

  @override
  void dispose() {
    buzz?.cancel();
    _note('missed'); // closed with the back button
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: ink,
        body: SafeArea(
          child: SizedBox(
            width: double.infinity,
            child: Column(children: [
              const Spacer(),
              Avatar(widget.from, size: 100),
              const SizedBox(height: 16),
              Text(widget.from, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
              Text('${widget.video ? 'Video' : 'Voice'} call', style: const TextStyle(color: Colors.white70)),
              const Spacer(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white), onPressed: () {
                  _note('declined');
                  widget.client.post('$_meetings/${widget.id}/act', {'do': 'decline'}).catchError((_) => null);
                  Navigator.pop(context);
                }, icon: const Icon(Icons.call_end), label: const Text('Decline')),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                  onPressed: () {
                    _note('in');
                    Navigator.pop(context);
                    openCall(widget.client, widget.id, video: widget.video, name: widget.from);
                  },
                  icon: Icon(widget.video ? Icons.videocam : Icons.call),
                  label: const Text('Accept'),
                ),
              ]),
              const SizedBox(height: 40),
            ]),
          ),
        ),
      );
}
