// The one call that is running. It lives above the app's screens, so going back does not end it: the call
// is tucked away, a green bar at the top brings it back, and only the red button hangs up.
import 'package:flutter/material.dart';
import 'api/api_client.dart';
import 'meeting_room.dart';
import 'theme.dart';

class ActiveCall {
  final ApiClient client;
  final Future<int?> meeting; // still being made when the call screen first shows
  final bool video;
  final String name;
  ActiveCall(this.client, this.meeting, this.video, this.name);
}

class Calls {
  static final current = ValueNotifier<ActiveCall?>(null);
  static final minimized = ValueNotifier<bool>(false);
  static final status = ValueNotifier<String>(''); // "Calling…" or how long it has run
  static final muted = ValueNotifier<bool>(false);
  // what the bar's buttons do, set by whatever screen is running the call
  static VoidCallback? mute, hangUp;
  static GlobalKey<NavigatorState>? _app;
  static var _inner = GlobalKey<NavigatorState>();
  static Route<void>? _slot;

  /// Shows the call at once. Only one runs at a time: a second request brings back the first.
  static void open(ApiClient client, Future<int?> meeting, {required bool video, String name = ''}) {
    if (current.value == null) {
      _inner = GlobalKey<NavigatorState>();
      status.value = 'Calling…';
      muted.value = false;
      mute = hangUp = null;
      current.value = ActiveCall(client, meeting, video, name);
    }
    expand();
  }

  static void expand() {
    final navigator = _app?.currentState;
    if (current.value == null || navigator == null) return;
    minimized.value = false;
    if (_slot?.isActive ?? false) return;
    // an empty screen under the call, so that the back button is the call's while it is in front
    _slot = PageRouteBuilder<void>(
      opaque: false,
      pageBuilder: (_, _, _) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (popped, _) async {
          if (popped) return;
          if (!(await _inner.currentState?.maybePop() ?? false)) minimize();
        },
        child: const SizedBox.expand(),
      ),
    );
    navigator.push(_slot!);
  }

  static void minimize() {
    minimized.value = true;
    _drop();
  }

  static void close() {
    mute = hangUp = null;
    current.value = null;
    minimized.value = false;
    _drop();
  }

  static void _drop() {
    final slot = _slot;
    _slot = null;
    if (slot != null && slot.isActive) slot.navigator?.removeRoute(slot);
  }
}

/// Puts the call, or the bar that leads back to it, over the whole app.
class CallHost extends StatelessWidget {
  final GlobalKey<NavigatorState> navigator;
  final Widget child;
  const CallHost({required this.navigator, required this.child, super.key});

  @override
  Widget build(BuildContext context) {
    Calls._app = navigator;
    return ListenableBuilder(
      listenable: Listenable.merge([Calls.current, Calls.minimized]),
      child: child,
      builder: (context, app) {
        final call = Calls.current.value;
        final away = call != null && Calls.minimized.value;
        return Stack(children: [
          Column(children: [
            if (away) _bar(call) else const SizedBox.shrink(),
            Expanded(child: MediaQuery.removePadding(context: context, removeTop: away, child: app!)),
          ]),
          if (call != null)
            Positioned.fill(
              child: Offstage(
                offstage: away,
                child: HeroControllerScope.none(
                  child: Navigator(key: Calls._inner, onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => _CallPage(call))),
                ),
              ),
            ),
        ]);
      },
    );
  }

  // no tooltips here: the bar sits above the app's screens, where there is nowhere to float one
  Widget _round(IconData icon, String label, Color fill, Color colour, VoidCallback tap) => Semantics(
        button: true,
        label: label,
        child: Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Material(
            color: fill,
            shape: const CircleBorder(),
            child: InkWell(key: ValueKey('bar $label'), customBorder: const CircleBorder(), onTap: tap, child: Padding(padding: const EdgeInsets.all(8), child: Icon(icon, color: colour, size: 20))),
          ),
        ),
      );

  Widget _bar(ActiveCall call) => Material(
        color: const Color(0xFF128C4A),
        child: SafeArea(
          bottom: false,
          child: InkWell(
            onTap: Calls.expand,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: Row(children: [
                Icon(call.video ? Icons.videocam : Icons.call, color: Colors.white, size: 18),
                const SizedBox(width: 10),
                Expanded(child: Text(call.name.isEmpty ? 'Tap to return to the call' : 'Tap to return to ${call.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14))),
                const SizedBox(width: 10),
                ListenableBuilder(
                  listenable: Listenable.merge([Calls.status, Calls.muted]),
                  builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(Calls.status.value.split('\n').first, style: const TextStyle(color: Colors.white, fontSize: 13)),
                    const SizedBox(width: 8),
                    if (Calls.mute != null) _round(Calls.muted.value ? Icons.mic_off : Icons.mic, Calls.muted.value ? 'Unmute' : 'Mute', Calls.muted.value ? Colors.white : Colors.white24, Calls.muted.value ? ink : Colors.white, () => Calls.mute?.call()),
                    _round(Icons.call_end, 'Hang up', Colors.red, Colors.white, () => Calls.hangUp?.call()),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// "Calling…" while the call is being set up, then the call itself.
class _CallPage extends StatefulWidget {
  final ActiveCall call;
  const _CallPage(this.call);
  @override
  State<_CallPage> createState() => _CallPageState();
}

class _CallPageState extends State<_CallPage> {
  int? meeting;
  String? problem;

  @override
  void initState() {
    super.initState();
    Calls.hangUp = _cancel; // until the call itself takes over
    widget.call.meeting.then((id) {
      if (mounted) setState(() => id == null ? problem = 'The call could not be started.' : meeting = id);
    }).catchError((Object e) {
      if (mounted) setState(() => problem = 'No call: ${e is ApiException ? e.message : e}');
    });
  }

  void _cancel() {
    // if the meeting is still being made, close it as soon as it exists
    if (meeting == null && problem == null) {
      final client = widget.call.client;
      widget.call.meeting.then((id) async {
        if (id != null) await client.post('/web/admin/tasks/meetings/$id/act', {'do': 'end'});
      }).catchError((_) {});
    }
    Calls.close();
  }

  @override
  Widget build(BuildContext context) {
    final call = widget.call;
    if (meeting != null) return MeetingRoom(call.client, meeting!, autoJoin: true, video: call.video, name: call.name, onClose: Calls.close, onMinimize: Calls.minimize);
    final who = call.name.isEmpty ? 'Call' : call.name;
    return Scaffold(
      backgroundColor: ink,
      body: SafeArea(
        child: SizedBox(
          width: double.infinity,
          child: Column(children: [
            Align(alignment: Alignment.centerLeft, child: IconButton(tooltip: 'Back to the app', onPressed: Calls.minimize, icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 30))),
            const Spacer(),
            Avatar(who, size: 120),
            const SizedBox(height: 20),
            Text(who, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(problem ?? 'Calling…', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70))),
            const Spacer(),
            IconButton.filled(tooltip: 'End', iconSize: 28, style: IconButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white, minimumSize: const Size(64, 64)), onPressed: _cancel, icon: const Icon(Icons.call_end)),
            const SizedBox(height: 32),
          ]),
        ),
      ),
    );
  }
}
