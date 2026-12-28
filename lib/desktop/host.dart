// The computer's side of a huddle: this PC shows its whole screen and, if allowed, takes the mouse and keyboard.
// Nothing is shared until the person at this PC says so, and a red window with Stop stays on top while it is.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../api/api_client.dart';
import '../store.dart';
import '../theme.dart';
import 'steps.dart';
import 'windows.dart';

const _base = '/web/admin/huddle';
const _ice = {
  'iceServers': [
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
  ],
  'sdpSemantics': 'unified-plan',
};

Map _m(dynamic v) => v is Map ? v : const {};
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
bool _on(dynamic v) => v == true || v == 1;

class HostGate extends StatefulWidget {
  final AppStore store;
  final Widget child;
  const HostGate({required this.store, required this.child, super.key});
  @override
  State<HostGate> createState() => _HostState();
}

class _HostState extends State<HostGate> {
  Map? asking, live;
  bool control = false, polling = false, busy = false, held = false, described = false;
  String? problem;
  Timer? look, poll;
  int since = 0;
  RTCPeerConnection? peer;
  RTCDataChannel? channel;
  MediaStream? screen;
  final early = <RTCIceCandidate>[];

  ApiClient? get client => widget.store.me == null ? null : widget.store.client;

  @override
  void initState() {
    super.initState();
    look = Timer.periodic(const Duration(seconds: 5), (_) => _look());
  }

  @override
  void dispose() {
    look?.cancel();
    _finish(tell: true);
    super.dispose();
  }

  Future<Map> _data(Future<dynamic> call) async {
    final r = _m(await call);
    return r['data'] is Map ? r['data'] as Map : r;
  }

  Future<void> _look() async {
    final c = client;
    if (c == null) {
      if (live != null) _finish(tell: false);
      return;
    }
    if (live != null || busy) return;
    try {
      final d = await _data(c.get('$_base/mine'));
      final next = d['asking'] is Map ? d['asking'] as Map : null;
      if (!mounted || next?['id'] == asking?['id']) return;
      setState(() => asking = next);
      if (next != null) pinInCorner(true);
      if (next == null) pinInCorner(false);
    } catch (_) {
      // try again on the next round
    }
  }

  Future<void> _answer(bool accept, {bool withControl = false}) async {
    final c = client, q = asking;
    if (c == null || q == null) return;
    setState(() { busy = true; problem = null; });
    try {
      final r = await _data(c.post('$_base/${q['id']}/answer', {'accept': accept, if (accept) 'can_control': withControl}));
      if (!accept) {
        asking = null;
        pinInCorner(false);
      } else {
        live = {..._m(r['huddle']), 'id': _m(r['huddle'])['id'] ?? q['id'], 'with': q['from']};
        asking = null;
        control = withControl;
        await _share();
      }
    } on ApiException catch (e) {
      problem = e.message;
    } catch (_) {
      problem = 'This computer could not share its screen.';
      _finish(tell: true);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _share() async {
    final screens = await desktopCapturer.getSources(types: [SourceType.Screen]);
    screen = await navigator.mediaDevices.getDisplayMedia({
      'video': {'deviceId': {'exact': screens.first.id}, 'mandatory': {'frameRate': 15.0}},
      'audio': false,
    });
    final pc = await createPeerConnection(_ice);
    peer = pc;
    for (final track in screen!.getVideoTracks()) {
      await pc.addTrack(track, screen!);
    }
    channel = await pc.createDataChannel('control', RTCDataChannelInit()..ordered = true);
    channel!.onDataChannelState = (s) {
      // tells the phone it may offer the full set of controls
      if (s == RTCDataChannelState.RTCDataChannelOpen) channel?.send(RTCDataChannelMessage(jsonEncode({'t': 'desktop'})));
    };
    channel!.onMessage = (m) => _told(m.text);
    pc.onIceCandidate = (cand) {
      if (cand.candidate != null) _signal('ice', jsonEncode(cand.toMap()));
    };
    pc.onConnectionState = (s) {
      if (peer == pc && s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) _finish(tell: true, why: 'The two computers could not connect directly.');
    };
    final offer = await pc.createOffer();
    await pc.setLocalDescription(offer);
    await _signal('offer', jsonEncode(offer.toMap()));
    since = 0;
    poll = Timer.periodic(const Duration(milliseconds: 1300), (_) => _signals());
  }

  Future<void> _signal(String kind, String payload) async {
    final id = live?['id'];
    if (id == null) return;
    try {
      await client?.post('$_base/$id/signal', {'kind': kind, 'payload': payload});
    } on ApiException catch (_) {}
  }

  Future<void> _signals() async {
    final id = live?['id'], c = client;
    if (id == null || c == null || polling) return;
    polling = true;
    try {
      final d = await _data(c.get('$_base/$id/signals', query: {'since': '$since'}));
      if (live?['id'] != id) return;
      if (d['status'] == 'ended' || d['status'] == 'declined') return _finish(tell: false);
      if (d.containsKey('canControl') && _on(d['canControl']) != control) setState(() => control = _on(d['canControl']));
      for (final s in d['signals'] is List ? d['signals'] as List : const []) {
        final signal = _m(s);
        if (_i(signal['id']) > since) since = _i(signal['id']);
        await _heard('${signal['kind']}', '${signal['payload']}');
      }
    } on ApiException catch (e) {
      if (e.status == 403 || e.status == 404 || e.status == 410) _finish(tell: false);
    } finally {
      polling = false;
    }
  }

  Future<void> _heard(String kind, String payload) async {
    try {
      final body = _m(jsonDecode(payload));
      if (kind == 'answer' && peer != null && !described) {
        await peer!.setRemoteDescription(RTCSessionDescription('${body['sdp']}', '${body['type']}'));
        described = true;
        for (final c in early) {
          await peer!.addCandidate(c);
        }
        early.clear();
      } else if (kind == 'ice') {
        final c = RTCIceCandidate('${body['candidate']}', body['sdpMid'] as String?, body['sdpMLineIndex'] == null ? null : _i(body['sdpMLineIndex']));
        described ? await peer?.addCandidate(c) : early.add(c);
      }
    } catch (_) {
      // a stale or broken message
    }
  }

  Future<void> _told(String text) async {
    if (!control || live == null) return;
    try {
      final action = _m(jsonDecode(text));
      if (action['t'] == 'setclip') {
        final value = '${action['text'] ?? ''}';
        if (value.length <= 16000) await Clipboard.setData(ClipboardData(text: value));
      } else if (action['t'] == 'getclip') {
        // only when the viewer presses Copy
        final value = (await Clipboard.getData('text/plain'))?.text ?? '';
        channel?.send(RTCDataChannelMessage(jsonEncode({'t': 'clip', 'text': value.length > 16000 ? value.substring(0, 16000) : value})));
      } else {
        if (action['t'] == 'down') held = true;
        if (action['t'] == 'up') held = false;
        perform(stepsFor(action));
      }
    } catch (_) {
      // a broken message does nothing
    }
  }

  void _finish({required bool tell, String? why}) {
    final id = live?['id'] ?? asking?['id'];
    final wasLive = live != null;
    if (tell && wasLive && id != null) client?.post('$_base/$id/end').catchError((_) => null);
    poll?.cancel();
    if (held) perform(stepsFor(const {'t': 'up'}));
    held = described = control = false;
    early.clear();
    channel?.close();
    peer?.close();
    screen?.getTracks().forEach((t) => t.stop());
    screen?.dispose();
    channel = null;
    peer = null;
    screen = null;
    live = null;
    asking = null;
    pinInCorner(false);
    if (mounted) setState(() => problem = why);
  }

  Widget _card(List<Widget> children) => Positioned.fill(
        child: Material(
          color: const Color(0xFFB3261E),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), textAlign: TextAlign.center, child: Column(mainAxisSize: MainAxisSize.min, children: children)),
              ),
            ),
          ),
        ),
      );

  ButtonStyle get _white => FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: ink, minimumSize: const Size(0, 40));

  @override
  Widget build(BuildContext context) => Stack(textDirection: TextDirection.ltr, children: [
        widget.child,
        if (live != null)
          _card([
            Text('${live!['with'] ?? 'A colleague'} ${control ? 'is controlling this computer' : 'can see your whole screen'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            FilledButton(style: _white, onPressed: () => _finish(tell: true), child: const Text('Stop sharing')),
          ])
        else if (asking != null)
          _card([
            Text('${asking!['from'] ?? 'A colleague'} wants to see your whole screen', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('Everything on this computer, not only the CRM.'),
            if (problem != null) Text(problem!),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              FilledButton(style: _white, onPressed: busy ? null : () => _answer(true, withControl: true), child: const Text('Allow control')),
              FilledButton(style: _white, onPressed: busy ? null : () => _answer(true), child: const Text('View only')),
              FilledButton(style: _white, onPressed: busy ? null : () => _answer(false), child: const Text('No')),
            ]),
          ]),
      ]);
}
