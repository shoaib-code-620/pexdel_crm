// Quick Huddle: ask a colleague to show their CRM, and watch (or work in) it from the phone.
// Speaks what the website's huddle page speaks: offer, answer and ice messages through the CRM.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'actions.dart';
import 'api/api_client.dart';
import 'theme.dart';

const _ice = {
  'iceServers': [
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
  ],
  'sdpSemantics': 'unified-plan',
};

Map _m(dynamic v) => v is Map ? v : const {};
List _l(dynamic v) => v is List ? v : const [];
bool _on(dynamic v) => v == true || v == 1;
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

/// Where a touch lands on their screen, 0 to 1 each way. Null on the black bars around it.
Offset? onTheirScreen(Offset touch, Size box, double videoWidth, double videoHeight) {
  if (box.isEmpty || videoWidth <= 0 || videoHeight <= 0) return null;
  final sx = box.width / videoWidth, sy = box.height / videoHeight, scale = sx < sy ? sx : sy;
  final w = videoWidth * scale, h = videoHeight * scale;
  final x = (touch.dx - (box.width - w) / 2) / w, y = (touch.dy - (box.height - h) / 2) / h;
  return x < 0 || x > 1 || y < 0 || y > 1 ? null : Offset(x, y);
}

class HuddleScreen extends StatefulWidget {
  final ApiClient client;
  const HuddleScreen(this.client, {super.key});
  @override
  State<HuddleScreen> createState() => _HuddleState();
}

class _HuddleState extends State<HuddleScreen> {
  static const base = '/web/admin/huddle';
  List<Map> people = const [];
  Map? huddle, asking; // the one I am watching; somebody wanting to see mine
  bool loaded = false, seeing = false, canControl = false, polling = false, joined = false, slow = false;
  bool desktop = false, dragging = false; // their side is the SIS Windows app; the finger drags
  Offset? lastAt, lastSpot;
  DateTime lastTap = DateTime(0), lastMove = DateTime(0);
  Timer? patience;
  String? error, note;
  Timer? timer, watch;
  int since = 0;
  RTCPeerConnection? peer;
  RTCDataChannel? channel;
  final video = RTCVideoRenderer();
  final early = <RTCIceCandidate>[];
  bool described = false, ready = false;
  Offset? touched; // where the last tap was sent from

  Future<Map> _get(String path, [Map<String, String>? query]) async {
    final r = _m(await widget.client.get(path, query: query));
    return r['data'] is Map ? r['data'] as Map : r;
  }

  @override
  void initState() {
    super.initState();
    video.initialize().then((_) {
      ready = true;
      video.onResize = () { if (mounted) setState(() {}); };
      _refresh();
    });
    timer = Timer.periodic(const Duration(seconds: 7), (_) => _refresh());
  }

  @override
  void dispose() {
    timer?.cancel();
    final id = huddle?['id'];
    if (id != null) widget.client.post('$base/$id/end').catchError((_) => null);
    _close();
    video.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!ready) return;
    try {
      final d = await _get('$base/people');
      Map? mine;
      try {
        mine = await _get('$base/mine');
      } on ApiException catch (_) {}
      if (!mounted) return;
      setState(() {
        people = [for (final p in _l(d['people'])) if (p is Map) p]..sort((a, b) => (_on(b['online']) ? 1 : 0) - (_on(a['online']) ? 1 : 0));
        asking = mine?['asking'] is Map ? mine!['asking'] as Map : null;
        loaded = true;
        error = null;
      });
      // already allowed, perhaps before this page was opened
      final live = _m(d['live']);
      if (huddle == null && live['role'] == 'guest' && live['status'] == 'active') _watch(live);
    } on ApiException catch (e) {
      if (mounted) setState(() { error = e.message; loaded = true; });
    }
  }

  Future<void> _ask(Map person) async {
    setState(() => note = null);
    try {
      final r = await _get2(widget.client.post('$base/request', {'host_id': _i(person['id'])}));
      if (mounted) _watch({..._m(r['huddle']), 'with': person['name']});
    } on ApiException catch (e) {
      if (mounted) setState(() => note = e.message);
    }
  }

  Future<Map> _get2(Future<dynamic> call) async {
    final r = _m(await call);
    return r['data'] is Map ? r['data'] as Map : r;
  }

  void _watch(Map h) {
    setState(() => huddle = h);
    since = 0;
    watch?.cancel();
    watch = Timer.periodic(const Duration(milliseconds: 1300), (_) => _signals());
    WakelockPlus.enable().catchError((_) {});
  }

  Future<void> _signals() async {
    final id = huddle?['id'];
    if (id == null || polling) return;
    polling = true;
    try {
      final d = await _get('$base/$id/signals', {'since': '$since'});
      if (!mounted || huddle?['id'] != id) return;
      if (_on(d['canControl']) != canControl) setState(() => canControl = _on(d['canControl']));
      if (d['status'] == 'declined') return _stop('They said no this time.');
      if (d['status'] == 'ended') return _stop('The huddle has ended.');
      for (final s in _l(d['signals'])) {
        final signal = _m(s);
        if (_i(signal['id']) > since) since = _i(signal['id']);
        await _heard('${signal['kind']}', '${signal['payload']}');
      }
    } on ApiException catch (e) {
      if (e.status == 403 || e.status == 404) _stop('The huddle has ended.');
    } finally {
      polling = false;
    }
  }

  Future<void> _peer() async {
    if (peer != null) return;
    final pc = await createPeerConnection(_ice);
    peer = pc;
    pc.onTrack = (e) {
      if (!mounted || e.streams.isEmpty) return;
      video.srcObject = e.streams.first;
      setState(() => seeing = true);
      patience?.cancel();
      patience = Timer(const Duration(seconds: 12), () {
        if (mounted && !joined) setState(() => slow = true);
      });
    };
    pc.onDataChannel = (c) {
      channel = c;
      c.onMessage = (m) async {
        try {
          final told = _m(jsonDecode(m.text));
          if (told['t'] == 'desktop' && mounted) setState(() => desktop = true);
          if (told['t'] == 'clip') {
            await Clipboard.setData(ClipboardData(text: '${told['text'] ?? ''}'));
            if (mounted) say(context, '${told['text'] ?? ''}'.isEmpty ? 'Their clipboard is empty.' : 'Copied to your phone.');
          }
        } catch (_) {}
      };
    };
    pc.onIceCandidate = (c) {
      if (c.candidate != null) _send('ice', jsonEncode(c.toMap()));
    };
    pc.onConnectionState = (s) {
      if (peer != pc) return;
      if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected && mounted) setState(() { joined = true; slow = false; });
      if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) _end('The two networks could not connect directly. Put both on the same Wi-Fi and ask again.');
    };
  }

  Future<void> _send(String kind, String payload) async {
    final id = huddle?['id'];
    if (id == null) return;
    try {
      await widget.client.post('$base/$id/signal', {'kind': kind, 'payload': payload});
    } on ApiException catch (_) {}
  }

  Future<void> _heard(String kind, String payload) async {
    try {
      final body = _m(jsonDecode(payload));
      if (kind == 'offer') {
        await _peer();
        final state = peer!.signalingState;
        if (state != null && state != RTCSignalingState.RTCSignalingStateStable) return;
        await peer!.setRemoteDescription(RTCSessionDescription('${body['sdp']}', '${body['type']}'));
        described = true;
        for (final c in early) {
          await peer!.addCandidate(c);
        }
        early.clear();
        await peer!.setLocalDescription(await peer!.createAnswer());
        final mine = await peer!.getLocalDescription();
        if (mine != null) await _send('answer', jsonEncode(mine.toMap()));
      } else if (kind == 'ice') {
        final c = RTCIceCandidate('${body['candidate']}', body['sdpMid'] as String?, body['sdpMLineIndex'] == null ? null : _i(body['sdpMLineIndex']));
        described ? await peer!.addCandidate(c) : early.add(c);
      }
    } catch (_) {
      // a stale or broken message
    }
  }

  void _close() {
    watch?.cancel();
    channel?.close();
    peer?.close();
    channel = null;
    peer = null;
    huddle = null;
    described = seeing = canControl = joined = slow = desktop = dragging = false;
    patience?.cancel();
    early.clear();
    if (ready) video.srcObject = null;
    WakelockPlus.disable().catchError((_) {});
  }

  void _stop(String why) {
    if (!mounted) return;
    setState(() { _close(); note = why; });
  }

  void _end(String why) {
    final id = huddle?['id'];
    _stop(why);
    if (id != null) widget.client.post('$base/$id/end').catchError((_) => null);
  }

  /// Their CRM only listens to this when they have handed over the mouse.
  bool _tell(Map<String, dynamic> action) {
    final why = !canControl
        ? 'Watching only: they have not let you click.'
        : channel?.state != RTCDataChannelState.RTCDataChannelOpen
            ? 'The control link to their computer is not open. Leave and ask again.'
            : null;
    if (why != null) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      say(context, why);
      return false;
    }
    channel!.send(RTCDataChannelMessage(jsonEncode(action)));
    return true;
  }

  void _tap(Offset spot, Offset at) {
    // a second quick tap nearby lands on the same spot, so Windows sees a double click
    final now = DateTime.now();
    if (desktop && lastAt != null && now.difference(lastTap) < const Duration(milliseconds: 500) && (spot - lastSpot!).distance < 24) at = lastAt!;
    lastAt = at;
    lastSpot = spot;
    lastTap = now;
    // the website sends where the pointer is before it clicks
    if (!_tell({'t': 'cursor', 'x': at.dx, 'y': at.dy}) || !_tell({'t': 'click', 'x': at.dx, 'y': at.dy})) return;
    setState(() => touched = spot);
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => touched = null);
    });
  }

  Future<void> _type() async {
    final text = await askText(context, 'Type into their screen');
    if (text == null) return;
    if (desktop) {
      _tell({'t': 'text', 'text': text});
      return;
    }
    for (final key in text.characters) {
      _tell({'t': 'key', 'key': key});
    }
  }

  /// Copy, paste, drag and the rest, when their side is a whole computer.
  Widget _desktopBar() {
    Widget b(String label, IconData icon, VoidCallback onTap, {bool on = false}) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ChoiceChip(avatar: Icon(icon, size: 16), label: Text(label), selected: on, showCheckmark: false, onSelected: (_) => onTap()),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        b('Drag', Icons.pan_tool_alt_outlined, () => setState(() => dragging = !dragging), on: dragging),
        b('Copy', Icons.copy, () {
          if (_tell({'t': 'shortcut', 'key': 'c'})) Future<void>.delayed(const Duration(milliseconds: 300), () => _tell({'t': 'getclip'}));
        }),
        b('Paste', Icons.paste, () async {
          final text = (await Clipboard.getData('text/plain'))?.text;
          if (text != null && text.isNotEmpty) _tell({'t': 'setclip', 'text': text});
          Future<void>.delayed(const Duration(milliseconds: 300), () => _tell({'t': 'shortcut', 'key': 'v'}));
        }),
        b('Select all', Icons.select_all, () => _tell({'t': 'shortcut', 'key': 'a'})),
        b('Undo', Icons.undo, () => _tell({'t': 'shortcut', 'key': 'z'})),
        b('Esc', Icons.close, () => _tell({'t': 'key', 'key': 'Escape'})),
        b('Tab', Icons.keyboard_tab, () => _tell({'t': 'key', 'key': 'Tab'})),
        b('Start', Icons.window, () => _tell({'t': 'key', 'key': 'Windows'})),
      ]),
    );
  }

  void _drag(String kind, Offset spot, Size box) {
    final at = onTheirScreen(spot, box, video.videoWidth.toDouble(), video.videoHeight.toDouble());
    if (kind == 'move' && DateTime.now().difference(lastMove) < const Duration(milliseconds: 40)) return;
    lastMove = DateTime.now();
    if (at != null) {
      _tell({'t': kind, 'x': at.dx, 'y': at.dy});
    } else if (kind == 'up') {
      _tell({'t': 'up'});
    }
  }

  Widget _watching() => Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(child: Text(seeing ? '${huddle!['with'] ?? 'Colleague'} · ${canControl ? 'you can click' : 'watching only'}' : 'Waiting for ${huddle!['with'] ?? 'them'} to allow it…', style: const TextStyle(fontWeight: FontWeight.w800))),
            if (canControl) ...[
              IconButton(tooltip: 'Type', onPressed: _type, icon: const Icon(Icons.keyboard_outlined)),
              IconButton(tooltip: 'Enter', onPressed: () => _tell({'t': 'key', 'key': 'Enter'}), icon: const Icon(Icons.keyboard_return)),
              IconButton(tooltip: 'Delete a letter', onPressed: () => _tell({'t': 'key', 'key': 'Backspace'}), icon: const Icon(Icons.backspace_outlined)),
              IconButton(tooltip: 'Scroll up', onPressed: () => _tell({'t': 'scroll', 'dx': 0, 'dy': -300}), icon: const Icon(Icons.keyboard_arrow_up)),
              IconButton(tooltip: 'Scroll down', onPressed: () => _tell({'t': 'scroll', 'dx': 0, 'dy': 300}), icon: const Icon(Icons.keyboard_arrow_down)),
            ],
          ]),
        ),
        if (desktop && canControl) _desktopBar(),
        if (desktop && canControl) const Text('Tap to click, hold to right-click, tap twice to open.', style: TextStyle(fontSize: 12, color: Colors.black54)),
        if (seeing && !canControl) const Text('Pinch to zoom. Turn the phone sideways for a bigger view.', style: TextStyle(fontSize: 12, color: Colors.black54)),
        Expanded(
          child: Container(
            margin: const EdgeInsets.all(8),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(14)),
            child: !seeing
                ? const Center(child: CircularProgressIndicator(color: brand))
                : InteractiveViewer(
                    maxScale: 6,
                    panEnabled: !dragging,
                    child: LayoutBuilder(
                      builder: (_, box) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onLongPressStart: !desktop || dragging
                            ? null
                            : (t) {
                                final at = onTheirScreen(t.localPosition, box.biggest, video.videoWidth.toDouble(), video.videoHeight.toDouble());
                                if (at != null && _tell({'t': 'right', 'x': at.dx, 'y': at.dy})) HapticFeedback.mediumImpact();
                              },
                        onPanStart: !dragging ? null : (d) => _drag('down', d.localPosition, box.biggest),
                        onPanUpdate: !dragging ? null : (d) { lastSpot = d.localPosition; _drag('move', d.localPosition, box.biggest); },
                        onPanEnd: !dragging ? null : (d) => _drag('up', d.localPosition, box.biggest),
                        onPanCancel: !dragging ? null : () => _tell({'t': 'up'}),
                        onTapUp: (t) {
                          final at = onTheirScreen(t.localPosition, box.biggest, video.videoWidth.toDouble(), video.videoHeight.toDouble());
                          if (at != null) _tap(t.localPosition, at);
                        },
                        child: Stack(children: [
                          Positioned.fill(child: RTCVideoView(video)),
                          if (!joined)
                            Positioned.fill(
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                    slow ? 'No picture yet. The phone and the computer cannot reach each other. Try the same Wi-Fi for both.' : 'Connecting to their computer…',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ),
                          if (touched != null)
                            Positioned(left: touched!.dx - 11, top: touched!.dy - 11, child: const IgnorePointer(child: Icon(Icons.radio_button_checked, size: 22, color: brand))),
                        ]),
                      ),
                    ),
                  ),
          ),
        ),
        Padding(padding: const EdgeInsets.only(bottom: 100), child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => _end('You left the huddle.'), icon: const Icon(Icons.call_end), label: Text(seeing ? 'Leave' : 'Cancel the request'))),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: topBar(context, 'Quick Huddle'),
        body: huddle != null
            ? _watching()
            : RefreshIndicator(
                color: brand,
                onRefresh: _refresh,
                child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 180), children: [
                  if (!loaded) const LinearProgressIndicator(color: brand),
                  if (error != null) Padding(padding: const EdgeInsets.all(16), child: Text(error!)),
                  if (note != null) Padding(padding: const EdgeInsets.all(8), child: Text(note!, style: const TextStyle(fontWeight: FontWeight.w700))),
                  if (asking != null)
                    Card(
                      child: ListTile(
                        title: Text('${asking!['from'] ?? 'A colleague'} wants to see your screen'),
                        subtitle: const Text('A phone cannot share its screen yet. Allow it from the CRM on your computer.'),
                        trailing: _on(asking!['must'])
                            ? null
                            : TextButton(
                                onPressed: () async {
                                  if (await send(context, () => widget.client.post('$base/${asking!['id']}/answer', {'accept': false}))) _refresh();
                                },
                                child: const Text('Decline')),
                      ),
                    ),
                  if (loaded && error == null) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Ask a colleague to show you their CRM. Nothing is shared until they allow it.')),
                  for (final p in people)
                    Card(
                      child: ListTile(
                        leading: Avatar('${p['name'] ?? ''}', size: 38),
                        title: Text('${p['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(_on(p['online']) ? 'At their desk' : 'Away'),
                        trailing: FilledButton(onPressed: _on(p['online']) ? () => _ask(p) : null, child: const Text('Ask')),
                      ),
                    ),
                ]),
              ),
      );
}
