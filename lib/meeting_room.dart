// A live meeting, in the same room as the website. The call is WebRTC between the people in it;
// the CRM only carries the short set-up messages, so this speaks exactly what meetings.js speaks.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'actions.dart';
import 'api/api_client.dart';
import 'theme.dart';
import 'web_forms.dart';

Map _m(dynamic v) => v is Map ? v : const {};
List _l(dynamic v) => v is List ? v : const [];
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

const _voice = {'echoCancellation': true, 'noiseSuppression': true, 'autoGainControl': true};
const _face = {'width': 640, 'height': 480, 'facingMode': 'user'};
const _stun = [
  {'urls': 'stun:stun.l.google.com:19302'},
];

/// Both sides offering at once: the one with the higher number gives way, as on the website.
bool isPolite(int me, int other) => me > other;

class _Peer {
  final int id;
  final String conn;
  final RTCPeerConnection pc;
  bool making = false, ignore = false, sent = false, remoteSet = false, dead = false;
  final videos = <String, MediaStream>{};
  Map kinds = {};
  final waiting = <RTCIceCandidate>[]; // candidates that came before their description
  RTCRtpSender? camSender;
  final cam = RTCVideoRenderer(), screen = RTCVideoRenderer();
  _Peer(this.id, this.conn, this.pc);
}

class MeetingRoom extends StatefulWidget {
  final ApiClient client;
  final int id;
  const MeetingRoom(this.client, this.id, {super.key});
  @override
  State<MeetingRoom> createState() => _RoomState();
}

class _RoomState extends State<MeetingRoom> {
  String get base => '/web/admin/tasks/meetings/${widget.id}';
  String title = 'Meeting', status = '';
  Map me = const {};
  List<Map> people = const [], entries = [];
  final peers = <int, _Peer>{};
  final later = <({int from, Map msg, DateTime at})>[];
  List ice = _stun;
  MediaStream? mic, cam;
  final myCam = RTCVideoRenderer();
  String? conn, error, note;
  bool joined = false, muted = false, busy = false, joining = false, question = false;
  int lastEntry = 0, lastSignal = 0;
  DateTime polled = DateTime(2000);
  final input = TextEditingController();
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    await myCam.initialize();
    try {
      final d = _m(_m(await widget.client.get(base))['data']);
      final meeting = _m(d['meeting']);
      title = '${meeting['title'] ?? d['title'] ?? title}';
      if (_l(d['ice']).isNotEmpty) ice = _l(d['ice']);
    } on ApiException catch (e) {
      error = e.message;
    }
    if (!mounted) return;
    setState(() {});
    await _poll();
    // quicker while connections are being set up: the website's limit is 120 requests a minute
    timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final settling = joined && peers.values.any((p) => p.pc.connectionState != RTCPeerConnectionState.RTCPeerConnectionStateConnected);
      final every = !joined ? 3000 : settling ? 1100 : 2000;
      if (!busy && DateTime.now().difference(polled).inMilliseconds >= every) _poll();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    if (joined) widget.client.post('$base/act', {'do': 'leave'}).catchError((_) => null);
    _hangup(quiet: true);
    myCam.dispose();
    input.dispose();
    super.dispose();
  }

  Future<void> _poll() async {
    busy = true;
    polled = DateTime.now();
    try {
      final r = await widget.client.get('$base/poll', query: {'entry': '$lastEntry', 'signal': '$lastSignal'});
      if (mounted) await _take(_m(_m(r)['data']));
    } on ApiException catch (e) {
      if (e.status == 403 || e.status == 404) {
        await _hangup();
        if (mounted) setState(() => error = 'This meeting is not open to you. It may have ended.');
      }
    } finally {
      busy = false;
    }
  }

  Future<void> _take(Map d) async {
    if (d['status'] == null) return;
    status = '${d['status']}';
    me = _m(d['me']);
    people = [for (final p in _l(d['people'])) if (p is Map) p];
    for (final e in _l(d['entries'])) {
      final entry = _m(e);
      if (_i(entry['id']) <= lastEntry) continue;
      lastEntry = _i(entry['id']);
      entries.add(entry);
    }
    if (joined && !joining) {
      if (status != 'live') {
        await _hangup();
        note = 'The meeting has ended.';
      } else if (me['state'] == 'joined' && me['conn'] != null && me['conn'] != conn) {
        await _hangup();
        note = 'You joined from another device, so this phone left the call.';
      } else if (me['state'] != 'joined') {
        await _rejoin();
      }
    }
    final signals = _l(d['signals']);
    for (final s in signals) {
      final signal = _m(s);
      if (_i(signal['id']) <= lastSignal) continue;
      lastSignal = _i(signal['id']);
      if (!joined) continue;
      try {
        later.add((from: _i(signal['from']), msg: _m(jsonDecode('${signal['payload']}')), at: DateTime.now()));
      } catch (_) {}
    }
    if (joined && !joining) {
      await _mesh();
      for (final x in List.of(later)) {
        if (await _heard(x.from, x.msg) || DateTime.now().difference(x.at).inSeconds > 30) later.remove(x);
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _join() async {
    setState(() { joining = true; note = null; });
    try {
      try {
        mic = await navigator.mediaDevices.getUserMedia({'audio': _voice, 'video': false});
      } catch (_) {
        note = 'No microphone: you can listen and write, but not speak.';
      }
      final d = _m(_m(await widget.client.post('$base/join'))['data']);
      conn = '${d['conn']}';
      joined = true;
      mic?.getAudioTracks().forEach((t) => t.enabled = !muted);
      await Helper.setSpeakerphoneOn(true);
      await WakelockPlus.enable();
      if (muted) await widget.client.post('$base/state', {'muted': true});
    } on ApiException catch (e) {
      await _hangup();
      note = e.message;
    } finally {
      joining = false;
      polled = DateTime(2000);
      if (mounted) setState(() {});
    }
  }

  /// The website took this phone for gone: back in with the same microphone and camera.
  Future<void> _rejoin() async {
    joining = true;
    try {
      final d = _m(_m(await widget.client.post('$base/join'))['data']);
      for (final id in List.of(peers.keys)) {
        await _drop(id);
      }
      later.clear();
      conn = '${d['conn']}';
    } on ApiException catch (e) {
      await _hangup();
      note = e.message;
    } finally {
      joining = false;
    }
  }

  Future<void> _drop(int id) async {
    final p = peers.remove(id);
    if (p == null) return;
    p.dead = true;
    p.cam.srcObject = null;
    p.screen.srcObject = null;
    await p.pc.close();
    await p.pc.dispose();
    await p.cam.dispose();
    await p.screen.dispose();
  }

  Future<void> _hangup({bool quiet = false}) async {
    joined = false;
    conn = null;
    later.clear();
    if (cam != null) myCam.srcObject = null;
    for (final id in List.of(peers.keys)) {
      await _drop(id);
    }
    for (final s in [mic, cam]) {
      for (final t in s?.getTracks() ?? const []) {
        await t.stop();
      }
      await s?.dispose();
    }
    mic = null;
    cam = null;
    try {
      await WakelockPlus.disable();
    } catch (_) {}
    if (!quiet && mounted) setState(() {});
  }

  Future<void> _leave() async {
    await _hangup();
    await send(context, () => widget.client.post('$base/act', {'do': 'leave'}));
    _poll();
  }

  /// Everybody in the call, connected to everybody else; nobody who has gone.
  Future<void> _mesh() async {
    final here = <int>{};
    for (final p in people) {
      final id = _i(p['id']), theirs = '${p['conn'] ?? ''}';
      if (p['state'] != 'joined' || id == _i(me['id']) || theirs.isEmpty) continue;
      here.add(id);
      if (peers[id] != null && peers[id]!.conn != theirs) await _drop(id);
      if (peers[id] == null) await _peer(id, theirs);
    }
    for (final id in List.of(peers.keys)) {
      if (!here.contains(id)) await _drop(id);
    }
  }

  Future<void> _peer(int id, String theirs) async {
    final pc = await createPeerConnection({'iceServers': ice, 'sdpSemantics': 'unified-plan'});
    final p = _Peer(id, theirs, pc);
    await p.cam.initialize();
    await p.screen.initialize();
    peers[id] = p;

    pc.onTrack = (e) {
      if (p.dead || e.track.kind != 'video' || e.streams.isEmpty) return;
      p.videos[e.streams.first.id] = e.streams.first;
      _sort(p);
    };
    pc.onRenegotiationNeeded = () => _offer(p);
    pc.onIceCandidate = (c) {
      // candidates found before the description went out travel inside it
      if (p.sent && c.candidate != null) _send(p, {'candidate': c.toMap()});
    };
    pc.onConnectionState = (s) {
      if (p.dead || !mounted) return;
      if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        setState(() => note = 'The connection to ${_name(p.id)} failed. Trying again. Another network may work better.');
        pc.restartIce();
      } else {
        setState(() {});
      }
    };

    if (mic != null && mic!.getAudioTracks().isNotEmpty) {
      await pc.addTrack(mic!.getAudioTracks().first, mic!);
    } else {
      await pc.addTransceiver(kind: RTCRtpMediaType.RTCRtpMediaTypeAudio, init: RTCRtpTransceiverInit(direction: TransceiverDirection.RecvOnly));
    }
    if (cam != null) p.camSender = await pc.addTrack(cam!.getVideoTracks().first, cam!);
  }

  Future<void> _offer(_Peer p) async {
    if (p.dead || p.making) return;
    p.making = true;
    try {
      final offer = await p.pc.createOffer();
      // an offer from the other side may have arrived meanwhile
      if (p.pc.signalingState == RTCSignalingState.RTCSignalingStateHaveRemoteOffer) return;
      await p.pc.setLocalDescription(offer);
      await _sendDescription(p);
    } catch (_) {
      // tried again on the next change
    } finally {
      p.making = false;
    }
  }

  /// Waits a moment so the network addresses go in one message, not one request each.
  Future<void> _sendDescription(_Peer p) async {
    for (var i = 0; i < 20 && !p.dead && p.pc.iceGatheringState != RTCIceGatheringState.RTCIceGatheringStateComplete; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (p.dead) return;
    final d = await p.pc.getLocalDescription();
    if (d == null) return;
    p.sent = true;
    await _send(p, {'description': d.toMap()});
  }

  Future<void> _send(_Peer p, Map<String, dynamic> msg) async {
    final body = {...msg, 'conn': conn, 'to': p.conn, if (msg['description'] != null) 'kinds': {if (cam != null) cam!.id: 'cam'}};
    try {
      await widget.client.post('$base/signal', {'to': p.id, 'payload': jsonEncode(body)});
    } on ApiException catch (_) {}
  }

  void _sort(_Peer p) {
    MediaStream? of(String kind) => p.videos.entries.where((e) => p.kinds[e.key] == kind).firstOrNull?.value;
    p.cam.srcObject = of('cam');
    p.screen.srcObject = of('screen');
    if (mounted) setState(() {});
  }

  /// False when the message is for a connection not set up yet and should wait.
  Future<bool> _heard(int from, Map msg) async {
    if (msg['to'] != conn) return true;
    final p = peers[from];
    if (p == null || msg['conn'] != p.conn) return false;
    if (msg['kinds'] != null) {
      p.kinds = _m(msg['kinds']);
      _sort(p);
    }
    try {
      final desc = _m(msg['description']), c = _m(msg['candidate']);
      if (desc.isNotEmpty) {
        final offer = desc['type'] == 'offer';
        final collision = offer && (p.making || (p.pc.signalingState != null && p.pc.signalingState != RTCSignalingState.RTCSignalingStateStable));
        p.ignore = !isPolite(_i(me['id']), p.id) && collision;
        if (p.ignore) return true;
        // phones do not give way on their own, as browsers do
        if (collision) await p.pc.setLocalDescription(RTCSessionDescription('', 'rollback'));
        await p.pc.setRemoteDescription(RTCSessionDescription('${desc['sdp']}', '${desc['type']}'));
        p.remoteSet = true;
        for (final w in p.waiting) {
          await p.pc.addCandidate(w);
        }
        p.waiting.clear();
        if (offer) {
          await p.pc.setLocalDescription(await p.pc.createAnswer());
          await _sendDescription(p);
        }
      } else if (c.isNotEmpty && !p.ignore) {
        final candidate = RTCIceCandidate('${c['candidate']}', c['sdpMid'] as String?, c['sdpMLineIndex'] == null ? null : _i(c['sdpMLineIndex']));
        p.remoteSet ? await p.pc.addCandidate(candidate) : p.waiting.add(candidate);
      }
    } catch (_) {
      // a stale offer
    }
    return true;
  }

  String _name(int id) => '${people.where((p) => _i(p['id']) == id).firstOrNull?['name'] ?? 'somebody'}';

  Future<void> _mute() async {
    setState(() => muted = !muted);
    mic?.getAudioTracks().forEach((t) => t.enabled = !muted);
    if (joined) await send(context, () => widget.client.post('$base/state', {'muted': muted}));
  }

  Future<void> _camera() async {
    if (cam != null) {
      for (final p in peers.values) {
        if (p.camSender != null) await p.pc.removeTrack(p.camSender!);
        p.camSender = null;
      }
      for (final t in cam!.getTracks()) {
        await t.stop();
      }
      myCam.srcObject = null;
      await cam!.dispose();
      cam = null;
    } else {
      try {
        cam = await navigator.mediaDevices.getUserMedia({'audio': false, 'video': _face});
        myCam.srcObject = cam;
        for (final p in peers.values) {
          p.camSender = await p.pc.addTrack(cam!.getVideoTracks().first, cam!);
        }
      } catch (_) {
        if (mounted) say(context, 'The camera could not be turned on.');
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _act(String what, {int? user}) async {
    await send(context, () => widget.client.post('$base/act', {'do': what, 'user': ?user}));
    await _poll();
  }

  Future<void> _write({int? parent}) async {
    var text = input.text.trim();
    if (parent != null) text = await askText(context, 'Your answer', required: true) ?? '';
    if (text.isEmpty || !mounted) return;
    final kind = parent != null ? 'answer' : question ? 'question' : 'chat';
    if (await send(context, () => widget.client.post('$base/say', {'kind': kind, 'body': text, 'parent': ?parent}))) {
      if (parent == null) input.clear();
      await _poll();
    }
  }

  Widget _tile(String name, RTCVideoRenderer? video, {bool off = false, bool mine = false, bool talking = false}) => Container(
        width: 108,
        height: 130,
        margin: const EdgeInsets.all(4),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: talking ? brand : hair, width: talking ? 3 : 1)),
        child: Stack(alignment: Alignment.center, children: [
          if (video?.srcObject != null) Positioned.fill(child: RTCVideoView(video!, mirror: mine, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)) else Avatar(name, size: 46),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(color: Colors.black54, padding: const EdgeInsets.all(3), child: Text('${off ? '🔇 ' : ''}$name', maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 11))),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final live = status == 'live';
    final runs = me['runs'] == true || me['runs'] == 1;
    final mayJoin = live && (const ['invited', 'joined', 'left'].contains(me['state']) || runs);
    final inCall = people.where((p) => p['state'] == 'joined').toList();
    final presenting = inCall.where((p) => (p['sharing'] == true || p['sharing'] == 1) && peers[_i(p['id'])]?.screen.srcObject != null).firstOrNull;
    final asking = runs && live ? people.where((p) => p['state'] == 'requested').toList() : const <Map>[];

    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(backgroundColor: paper, title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)), actions: [
        if (runs && live)
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'invite') {
                await webForm(context, widget.client, 'Invite people', '$base/invite', const [Field('people', 'People', kind: Kind.many, lookup: 'users', required: true)]);
                _poll();
              } else if (await confirm(context, 'End the meeting for everybody?', yes: 'End') && mounted) {
                _act('end');
              }
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'invite', child: Text('Invite people')), PopupMenuItem(value: 'end', child: Text('End the meeting'))],
          ),
      ]),
      body: SafeArea(
        child: error != null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!)))
            : Column(children: [
                if (status.isEmpty) const LinearProgressIndicator(color: brand),
                if (status.isNotEmpty && !live) Padding(padding: const EdgeInsets.all(8), child: Text(const {'queued': 'Waiting for a room', 'reserved': 'A room is being held', 'ended': 'This meeting has ended', 'lapsed': 'Missed', 'cancelled': 'Cancelled'}[status] ?? status)),
                if (note != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Text(note!, style: const TextStyle(color: Colors.red))),
                for (final p in asking)
                  ListTile(
                    title: Text('${p['name']} is asking to join'),
                    trailing: Wrap(children: [
                      TextButton(onPressed: () => _act('let_in', user: _i(p['id'])), child: const Text('Let in')),
                      TextButton(onPressed: () => _act('turn_away', user: _i(p['id'])), child: const Text('Decline')),
                    ]),
                  ),
                if (presenting != null)
                  Expanded(
                    flex: 2,
                    child: Column(children: [
                      Text('${presenting['name']} is presenting'),
                      Expanded(child: ColoredBox(color: Colors.black, child: InteractiveViewer(child: RTCVideoView(peers[_i(presenting['id'])]!.screen)))),
                    ]),
                  ),
                SizedBox(
                  height: 140,
                  child: inCall.isEmpty
                      ? const Center(child: Text('Nobody is in the call yet.'))
                      : ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                          for (final p in inCall)
                            _i(p['id']) == _i(me['id'])
                                ? _tile('You', joined ? myCam : null, off: muted, mine: true)
                                : _tile('${p['name']}', peers[_i(p['id'])]?.cam, off: p['muted'] == true || p['muted'] == 1, talking: p['speaking'] == true),
                        ]),
                ),
                Wrap(spacing: 10, alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  if (mayJoin && !joined) FilledButton.icon(onPressed: joining ? null : _join, icon: const Icon(Icons.call), label: Text(joining ? 'Joining…' : 'Join the call')),
                  if (live && me['state'] == 'declined' || live && me['state'] == null && !runs) OutlinedButton(onPressed: () => _act('ask'), child: const Text('Ask to join')),
                  if (status == 'reserved' && runs) FilledButton(onPressed: () => _act('claim'), child: const Text('Start now')),
                  if (live) IconButton.filledTonal(tooltip: muted ? 'Turn on microphone' : 'Turn off microphone', onPressed: _mute, icon: Icon(muted ? Icons.mic_off : Icons.mic)),
                  if (joined) IconButton.filledTonal(tooltip: cam == null ? 'Turn on camera' : 'Turn off camera', onPressed: _camera, icon: Icon(cam == null ? Icons.videocam_off : Icons.videocam)),
                  if (joined) IconButton.filled(tooltip: 'Leave', style: IconButton.styleFrom(backgroundColor: Colors.red), onPressed: _leave, icon: const Icon(Icons.call_end, color: Colors.white)),
                ]),
                const Divider(),
                Expanded(
                  flex: 3,
                  child: ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    itemCount: entries.length,
                    itemBuilder: (_, i) {
                      final e = entries[entries.length - 1 - i];
                      final kind = '${e['kind']}', who = '${_m(e['who'])['name'] ?? 'Somebody'}';
                      if (kind == 'system') return Center(child: Padding(padding: const EdgeInsets.all(4), child: Text('${e['body']}', style: const TextStyle(color: Colors.black45, fontSize: 12))));
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('$who  ·  ${e['at'] ?? ''}${kind == 'chat' ? '' : '  ·  $kind'}', style: const TextStyle(fontSize: 11.5, color: Colors.black54)),
                        subtitle: Text('${e['body']}', style: const TextStyle(fontSize: 15, color: ink)),
                        trailing: kind == 'question' ? TextButton(onPressed: () => _write(parent: _i(e['id'])), child: const Text('Answer')) : null,
                      );
                    },
                  ),
                ),
                if (live)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                    child: Row(children: [
                      FilterChip(label: const Text('Question'), selected: question, onSelected: (v) => setState(() => question = v)),
                      const SizedBox(width: 6),
                      Expanded(child: TextField(controller: input, minLines: 1, maxLines: 3, decoration: const InputDecoration(hintText: 'Write a message'))),
                      IconButton.filled(onPressed: _write, icon: const Icon(Icons.send_rounded)),
                    ]),
                  ),
              ]),
      ),
    );
  }
}
