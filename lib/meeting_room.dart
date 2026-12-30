// A live meeting, in the same room as the website. The call is WebRTC between the people in it;
// the CRM only carries the short set-up messages, so this speaks exactly what meetings.js speaks.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'actions.dart';
import 'agent_orb.dart';
import 'api/api_client.dart';
import 'call_host.dart';
import 'call_log.dart';
import 'ring.dart';
import 'theme.dart';
import 'web_forms.dart';

Map _m(dynamic v) => v is Map ? v : const {};
List _l(dynamic v) => v is List ? v : const [];
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

const _room = Color(0xFF131314), _tileColour = Color(0xFF2D2E30), _button = Color(0xFF3C4043);
const _off = Color(0xFFF9DEDC), _offIcon = Color(0xFF8C1D18), _speaking = Color(0xFF8AB4F8);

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
  /// Opened as a call: go straight in and look like a phone call, not a meeting. [name] is who it is with.
  final bool autoJoin, video;
  final String name;
  final VoidCallback? onClose, onMinimize; // a call is not a page: it is closed or tucked away by its host
  const MeetingRoom(this.client, this.id, {this.autoJoin = false, this.video = false, this.name = '', this.onClose, this.onMinimize, super.key});
  @override
  State<MeetingRoom> createState() => _RoomState();
}

class _RoomState extends State<MeetingRoom> with HidesOrb {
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
  int lastEntry = 0, lastSignal = 0, seen = 0;
  bool front = true, loud = true;
  String? panel; // 'chat' or 'people' when one is open
  DateTime polled = DateTime(2000);
  final input = TextEditingController();
  Timer? timer;

  @override
  void initState() {
    super.initState();
    // as on any phone: a voice call starts at the ear, a video call on the speaker
    if (widget.autoJoin) {
      loud = widget.video;
      Calls.mute = _mute;
      Calls.hangUp = () => _endCall();
    }
    _start();
    if (widget.autoJoin) second = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  // a call: how long it has run, and when to put it down by itself
  Timer? second;
  @override
  bool get hidesOrb => !widget.autoJoin; // a call covers the face itself, and tucked away should not hide it
  int waited = 0, talked = 0, alone = 0;
  bool answered = false, tried = false, closing = false, sounding = false;
  int stuck = 0;

  bool get _connected => peers.values.any((p) => p.pc.connectionState == RTCPeerConnectionState.RTCPeerConnectionStateConnected);

  List<Map> get _others => [for (final p in people) if (p['state'] == 'joined' && _i(p['id']) != _i(me['id'])) p];

  void _tick() {
    if (!mounted || closing) return;
    if (joined && _others.isNotEmpty) {
      answered = true;
      alone = 0;
      talked++;
    } else if (joined) {
      answered ? alone++ : waited++;
    }
    // the caller hears it ringing until somebody picks up
    final ringing = joined && !answered && _on(me['runs']);
    if (ringing != sounding) {
      sounding = ringing;
      ringing ? Ring.calling() : Ring.stop();
    }
    stuck = joined && _others.isNotEmpty && !_connected ? stuck + 1 : 0;
    final asked = [for (final p in people) if (_i(p['id']) != _i(me['id'])) p];
    final refused = !answered && asked.isNotEmpty && asked.every((p) => p['state'] == 'declined');
    // the others hung up, said no, or nobody picked up
    if (refused) {
      _endCall(say: 'Call declined');
    } else if (alone >= 5 || waited >= 45) {
      _endCall(say: answered ? 'Call ended' : 'No answer');
    } else {
      setState(() {});
      Calls.status.value = _callState;
    }
  }

  Future<void> _endCall({String? say}) async {
    if (closing) return;
    closing = true;
    final what = _on(me['runs']) && _others.length <= 1 ? 'end' : 'leave';
    final messenger = ScaffoldMessenger.of(context);
    if (joined) {
      await _hangup(quiet: true);
      widget.client.post('$base/act', {'do': what}).catchError((_) => null);
    }
    if (!mounted) return;
    if (say != null) messenger.showSnackBar(SnackBar(content: Text(say)));
    widget.onClose?.call();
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
    if (mounted && widget.autoJoin && error == null) await _walkIn();
    if (mounted) setState(() => tried = true);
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
    second?.cancel();
    if (widget.autoJoin) Ring.stop();
    if (joined) widget.client.post('$base/act', {'do': 'leave'}).catchError((_) => null);
    _hangup(quiet: true);
    myCam.dispose();
    input.dispose();
    super.dispose();
  }

  /// Brings more people into the call that is running; their app rings.
  Future<void> _addPeople() async {
    try {
      final d = _m(_m(await widget.client.get('/web/chat'))['data']);
      final here = {for (final p in people) if (p['state'] == 'joined') _i(p['id'])};
      final list = [for (final p in _l(d['people'])) if (p is Map && !here.contains(_i(p['id'])) && _i(p['id']) != _i(_m(d['me'])['id'])) (id: _i(p['id']), name: '${p['name'] ?? ''}')];
      if (!mounted) return;
      final chosen = await pickPeople(context, list, title: 'Add people to the call', yes: 'Add');
      if (chosen == null) return;
      await widget.client.post('$base/invite', {'people': [for (final p in chosen) p.id]});
      if (mounted) say(context, 'Invited. Their app rings if it is open.');
      await _poll();
    } on ApiException catch (e) {
      if (mounted) say(context, 'Not added: ${e.message}');
    }
  }

  String get _callState {
    if (error != null) return 'This call has ended';
    if (!joined) return !tried || joining ? 'Connecting…' : note ?? 'This call has ended';
    if (_others.isEmpty) return answered ? 'Call ended' : 'Calling…';
    if (!_connected) return stuck < 15 ? 'Connecting…' : 'Cannot connect.\nHang up and call again.';
    return '${(talked ~/ 60).toString().padLeft(2, '0')}:${(talked % 60).toString().padLeft(2, '0')}';
  }

  /// The call as a phone shows it: who, how long, and the buttons.
  Widget _callScreen() {
    final others = _others;
    final who = widget.name.isNotEmpty ? widget.name : others.isNotEmpty ? others.map((p) => p['name']).join(', ') : 'Call';
    final pictures = [for (final p in others) if (peers[_i(p['id'])] case final peer? when peer.screen.srcObject != null || peer.cam.srcObject != null) peer.screen.srcObject != null ? peer.screen : peer.cam];
    Widget button(IconData icon, String label, VoidCallback? tap, {bool on = false, Color? fill}) => Column(mainAxisSize: MainAxisSize.min, children: [
          IconButton.filled(
            tooltip: label,
            iconSize: 28,
            style: IconButton.styleFrom(backgroundColor: fill ?? (on ? Colors.white : Colors.white24), foregroundColor: fill != null ? Colors.white : on ? ink : Colors.white, minimumSize: const Size(60, 60)),
            onPressed: tap,
            icon: Icon(icon),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]);
    return Scaffold(
        backgroundColor: ink,
        body: SafeArea(
          child: Stack(children: [
            if (pictures.isNotEmpty)
              Positioned.fill(child: Column(children: [for (final v in pictures) Expanded(child: RTCVideoView(v, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover))])),
            Positioned.fill(
              child: Column(children: [
                const SizedBox(height: 36),
                if (pictures.isEmpty) ...[const Spacer(), Avatar(who, size: 120), const SizedBox(height: 20)],
                Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(who, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800))),
                const SizedBox(height: 6),
                Text(_callState, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 15)),
                if (joined && others.length > 1) Text('${others.length + 1} people', style: const TextStyle(color: Colors.white54)),
                const Spacer(),
                if (joined)
                  Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    button(muted ? Icons.mic_off : Icons.mic, 'Mute', _mute, on: muted),
                    button(loud ? Icons.volume_up : Icons.hearing, 'Speaker', _speaker, on: loud),
                    button(cam == null ? Icons.videocam_off : Icons.videocam, 'Video', _camera, on: cam != null),
                    if (cam != null) button(Icons.cameraswitch_outlined, 'Flip', _flip),
                    button(Icons.person_add_alt, 'Add', _addPeople),
                  ]),
                const SizedBox(height: 22),
                button(Icons.call_end, joined ? 'End' : 'Close', () => _endCall(), fill: Colors.red),
                const SizedBox(height: 24),
              ]),
            ),
            if (cam != null)
              Positioned(
                right: 12,
                top: 12,
                width: 100,
                height: 140,
                child: ClipRRect(borderRadius: BorderRadius.circular(14), child: RTCVideoView(myCam, mirror: front, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)),
              ),
            Positioned(left: 4, top: 0, child: IconButton(tooltip: 'Back to the app', onPressed: widget.onMinimize, icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 30))),
          ]),
        ),
    );
  }

  Future<void> _walkIn() async {
    if (status == 'reserved' && _on(me['runs'])) await _act('claim');
    if (!mounted || status != 'live' || !(const ['invited', 'joined', 'left'].contains(me['state']) || _on(me['runs']))) return;
    await _join();
    if (mounted && joined && widget.video && cam == null) await _camera();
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
        if (mounted) setState(() => error = 'This meeting is not open to you. It may have ended.\n\nMeeting ${widget.id}: ${e.message}');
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
      await Helper.setSpeakerphoneOn(widget.autoJoin ? loud : true);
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
    // Both offering at once tangles the set-up, so one side goes first. The other offers only if nothing comes.
    pc.onRenegotiationNeeded = () {
      if (p.remoteSet || !isPolite(_i(me['id']), p.id)) {
        _offer(p);
      } else {
        Future<void>.delayed(const Duration(seconds: 7), () {
          if (!p.dead && !p.remoteSet) _offer(p);
        });
      }
    };
    pc.onIceCandidate = (c) {
      // candidates found before the description went out travel inside it
      if (p.sent && c.candidate != null) _send(p, {'candidate': c.toMap()});
    };
    pc.onIceConnectionState = (s) => debugPrint('call: ice ${p.id} $s');
    pc.onConnectionState = (s) {
      debugPrint('call: connection ${p.id} $s');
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
      if (await p.pc.getSignalingState() == RTCSignalingState.RTCSignalingStateHaveRemoteOffer) return;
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
    // a lost description leaves the call hanging, so it is worth a few tries
    for (var i = 0; i < 4 && !p.dead; i++) {
      try {
        await widget.client.post('$base/signal', {'to': p.id, 'payload': jsonEncode(body)});
        debugPrint('call: sent ${msg.keys.first} to ${p.id}');
        return;
      } on ApiException catch (e) {
        debugPrint('call: ${msg.keys.first} not sent to ${p.id}: ${e.status} ${e.message}');
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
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
        // asked of the connection itself: the remembered state lags behind
        final state = await p.pc.getSignalingState();
        final waiting = state != null && state != RTCSignalingState.RTCSignalingStateStable;
        final collision = offer && (p.making || waiting);
        debugPrint('call: got ${desc['type']} from $from, state=$state making=${p.making}');
        p.ignore = !isPolite(_i(me['id']), p.id) && collision;
        if (p.ignore) return true;
        // phones do not give way on their own, as browsers do
        if (offer && waiting) await p.pc.setLocalDescription(RTCSessionDescription('', 'rollback'));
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
    } catch (e) {
      debugPrint('call: signal from $from not applied: $e'); // usually a stale offer
    }
    return true;
  }

  String _name(int id) => '${people.where((p) => _i(p['id']) == id).firstOrNull?['name'] ?? 'somebody'}';

  Future<void> _mute() async {
    setState(() => muted = !muted);
    if (widget.autoJoin) Calls.muted.value = muted;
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
        if (widget.autoJoin && !loud) await _speaker(); // a video call is held away from the ear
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

  Future<void> _flip() async {
    final track = cam?.getVideoTracks().firstOrNull;
    if (track == null) return;
    await Helper.switchCamera(track);
    setState(() => front = !front);
  }

  Future<void> _speaker() async {
    setState(() => loud = !loud);
    await Helper.setSpeakerphoneOn(loud);
  }

  bool _on(dynamic v) => v == true || v == 1;

  /// One person: their video, or their initials on a dark tile.
  Widget _tile(Map p, {bool small = false}) {
    final mine = _i(p['id']) == _i(me['id']);
    final name = mine ? 'You' : '${p['name'] ?? ''}';
    final video = mine ? (cam != null ? myCam : null) : peers[_i(p['id'])]?.cam;
    final off = mine ? muted : _on(p['muted']);
    final connecting = !mine && joined && peers[_i(p['id'])]?.pc.connectionState != RTCPeerConnectionState.RTCPeerConnectionStateConnected;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
          color: _tileColour, borderRadius: BorderRadius.circular(small ? 14 : 18), border: Border.all(color: _on(p['speaking']) && !off ? _speaking : Colors.white12, width: _on(p['speaking']) && !off ? 3 : 1)),
      child: Stack(fit: StackFit.expand, children: [
        if (video?.srcObject != null)
          RTCVideoView(video!, mirror: mine && front, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
        else
          Center(child: Avatar(mine ? '${p['name'] ?? 'You'}' : name, size: small ? 40 : 84)),
        Positioned(
          left: 8,
          right: 8,
          bottom: 6,
          child: Row(children: [
            if (off) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.mic_off, color: Colors.white, size: 15)),
            Flexible(child: Text(connecting ? '$name · connecting…' : name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: small ? 11 : 13, fontWeight: FontWeight.w600, shadows: const [Shadow(blurRadius: 4)]))),
          ]),
        ),
      ]),
    );
  }

  /// The others fill the screen and you sit in the corner, as in Meet.
  Widget _stage(List<Map> inCall) {
    final mine = inCall.where((p) => _i(p['id']) == _i(me['id'])).firstOrNull;
    final others = inCall.where((p) => _i(p['id']) != _i(me['id'])).toList();
    final presenting = others.where((p) => _on(p['sharing']) && peers[_i(p['id'])]?.screen.srcObject != null).firstOrNull;

    if (presenting != null) {
      return Column(children: [
        Padding(padding: const EdgeInsets.all(4), child: Text('${presenting['name']} is presenting', style: const TextStyle(color: Colors.white70))),
        Expanded(child: InteractiveViewer(maxScale: 5, child: RTCVideoView(peers[_i(presenting['id'])]!.screen))),
        SizedBox(
          height: 110,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.all(6), children: [
            for (final p in inCall) Padding(padding: const EdgeInsets.only(right: 6), child: SizedBox(width: 96, child: _tile(p, small: true))),
          ]),
        ),
      ]);
    }
    if (others.isEmpty) {
      return Padding(padding: const EdgeInsets.all(8), child: mine == null ? const SizedBox.shrink() : _tile(mine));
    }

    final columns = others.length <= 2 ? 1 : 2;
    final rows = (others.length / columns).ceil();
    return Stack(children: [
      Padding(
        padding: const EdgeInsets.all(5),
        child: Column(children: [
          for (var r = 0; r < rows; r++)
            Expanded(
              child: Row(children: [
                for (var c = r * columns; c < (r + 1) * columns && c < others.length; c++) Expanded(child: Padding(padding: const EdgeInsets.all(3), child: _tile(others[c]))),
              ]),
            ),
        ]),
      ),
      if (mine != null) Positioned(right: 16, bottom: 16, width: 100, height: 140, child: _tile(mine, small: true)),
    ]);
  }

  Widget _round(IconData icon, String tip, VoidCallback? tap, {Color? fill, Color colour = Colors.white, double width = 52, int badge = 0}) => Badge(
        isLabelVisible: badge > 0,
        label: Text('$badge'),
        child: Tooltip(
          message: tip,
          child: Material(
            color: fill ?? _button,
            borderRadius: BorderRadius.circular(28),
            child: InkWell(borderRadius: BorderRadius.circular(28), onTap: tap, child: SizedBox(width: width, height: 52, child: Icon(icon, color: colour, semanticLabel: tip))),
          ),
        ),
      );

  Widget _controls(bool runs, bool live) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 14),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _round(cam == null ? Icons.videocam_off : Icons.videocam, cam == null ? 'Turn on camera' : 'Turn off camera', _camera, fill: cam == null ? _off : null, colour: cam == null ? _offIcon : Colors.white),
          _round(muted ? Icons.mic_off : Icons.mic, muted ? 'Turn on microphone' : 'Turn off microphone', _mute, fill: muted ? _off : null, colour: muted ? _offIcon : Colors.white),
          _round(Icons.chat_bubble_outline, 'Chat', () => _open('chat'), badge: entries.length - seen),
          _round(Icons.people_outline, 'People', () => _open('people')),
          if (runs && live)
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (v) async {
                if (v == 'invite') {
                  await webForm(context, widget.client, 'Invite people', '$base/invite', const [Field('people', 'People', kind: Kind.many, lookup: 'users', required: true)]);
                  _poll();
                } else if (await confirm(context, 'End the meeting for everybody?', yes: 'End') && mounted) {
                  _act('end');
                }
              },
              itemBuilder: (_) => const [PopupMenuItem(value: 'invite', child: Text('Invite people')), PopupMenuItem(value: 'end', child: Text('End the meeting'))],
              child: Container(width: 44, height: 52, decoration: BoxDecoration(color: _button, borderRadius: BorderRadius.circular(28)), child: const Icon(Icons.more_vert, color: Colors.white)),
            ),
          _round(Icons.call_end, 'Leave', _leave, fill: const Color(0xFFEA4335), width: 64),
        ]),
      );

  void _open(String name) => setState(() {
        panel = name;
        if (name == 'chat') seen = entries.length;
      });

  Widget _chat(bool live) => Column(children: [
        Expanded(
          child: entries.isEmpty
              ? const Center(child: Text('No messages yet.'))
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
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
              Expanded(child: TextField(controller: input, minLines: 1, maxLines: 3, decoration: const InputDecoration(hintText: 'Send a message'))),
              IconButton.filled(onPressed: _write, icon: const Icon(Icons.send_rounded)),
            ]),
          ),
      ]);

  Widget _peopleList() => ListView(children: [
        for (final p in people)
          ListTile(
            leading: Avatar('${p['name'] ?? ''}', size: 38),
            title: Text('${p['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(const {'joined': 'In the call', 'invited': 'Invited', 'requested': 'Asking to join', 'declined': 'Declined', 'left': 'Left'}['${p['state']}'] ?? '${p['state']}'),
            trailing: p['state'] == 'joined' ? Icon((_i(p['id']) == _i(me['id']) ? muted : _on(p['muted'])) ? Icons.mic_off : Icons.mic, size: 20) : null,
          ),
      ]);

  Widget _panel(bool live) => Positioned.fill(
        child: Column(children: [
          Expanded(flex: 1, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => setState(() => panel = null), child: const ColoredBox(color: Colors.black45))),
          Expanded(
            flex: 3,
            child: Material(
              color: paper,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
                  child: Row(children: [
                    Expanded(child: Text(panel == 'chat' ? 'In-call messages' : 'People', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                    IconButton(tooltip: 'Close', onPressed: () => setState(() => panel = null), icon: const Icon(Icons.close)),
                  ]),
                ),
                Expanded(child: panel == 'chat' ? _chat(live) : _peopleList()),
              ]),
            ),
          ),
        ]),
      );

  /// Before joining: who is in, and the two switches.
  Widget _lobby(List<Map> inCall, bool live, bool mayJoin, bool runs) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Text(title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            Text(
                !live
                    ? const {'queued': 'Waiting for a room', 'reserved': 'A room is being held', 'ended': 'This meeting has ended', 'lapsed': 'Missed', 'cancelled': 'Cancelled'}[status] ?? status
                    : inCall.isEmpty
                        ? 'No one else is here yet'
                        : '${inCall.map((p) => p['name']).join(', ')} ${inCall.length == 1 ? 'is' : 'are'} in the call',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 28),
            if (live) _round(muted ? Icons.mic_off : Icons.mic, muted ? 'Turn on microphone' : 'Turn off microphone', _mute, fill: muted ? _off : null, colour: muted ? _offIcon : Colors.white),
            const SizedBox(height: 28),
            if (mayJoin) FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(200, 52), backgroundColor: brand), onPressed: joining ? null : _join, child: Text(joining ? 'Joining…' : 'Join now')),
            if (live && !mayJoin && !runs) FilledButton(onPressed: () => _act('ask'), child: const Text('Ask to join')),
            if (status == 'reserved' && runs) FilledButton(onPressed: () => _act('claim'), child: const Text('Start now')),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (widget.autoJoin) return _callScreen();
    final live = status == 'live';
    final runs = _on(me['runs']);
    final mayJoin = live && (const ['invited', 'joined', 'left'].contains(me['state']) || runs);
    final inCall = people.where((p) => p['state'] == 'joined').toList();
    final asking = runs && live ? people.where((p) => p['state'] == 'requested').toList() : const <Map>[];
    if (panel == 'chat') seen = entries.length;

    return PopScope(
      canPop: panel == null && !joined,
      onPopInvokedWithResult: (popped, _) async {
        if (popped) return;
        if (panel != null) return setState(() => panel = null);
        if (await confirm(context, 'Leave the call?', yes: 'Leave') && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: _room,
        body: SafeArea(
          child: error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)), const SizedBox(height: 16), FilledButton(style: FilledButton.styleFrom(backgroundColor: brand), onPressed: () => Navigator.maybePop(context), child: const Text('Close'))])))
              : Stack(children: [
                  Column(children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
                      child: Row(children: [
                        IconButton(tooltip: 'Back', onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back, color: Colors.white)),
                        Expanded(child: Text(joined ? title : '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600))),
                        if (joined) IconButton(tooltip: 'Add people', onPressed: _addPeople, icon: const Icon(Icons.person_add_alt, color: Colors.white)),
                        if (joined && cam != null) IconButton(tooltip: 'Switch camera', onPressed: _flip, icon: const Icon(Icons.cameraswitch_outlined, color: Colors.white)),
                        if (joined) IconButton(tooltip: loud ? 'Use the earpiece' : 'Use the speaker', onPressed: _speaker, icon: Icon(loud ? Icons.volume_up : Icons.hearing, color: Colors.white)),
                      ]),
                    ),
                    if (status.isEmpty) const LinearProgressIndicator(color: brand),
                    if (note != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Text(note!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFF28B82)))),
                    for (final p in asking)
                      Card(
                        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        child: ListTile(
                          title: Text('${p['name']} wants to join'),
                          trailing: Wrap(children: [
                            TextButton(onPressed: () => _act('turn_away', user: _i(p['id'])), child: const Text('Deny')),
                            TextButton(onPressed: () => _act('let_in', user: _i(p['id'])), child: const Text('Admit')),
                          ]),
                        ),
                      ),
                    Expanded(child: joined ? _stage(inCall) : status.isEmpty ? const SizedBox.shrink() : _lobby(inCall, live, mayJoin, runs)),
                    if (joined) _controls(runs, live),
                  ]),
                  if (panel != null) _panel(live),
                ]),
        ),
      ),
    );
  }
}
