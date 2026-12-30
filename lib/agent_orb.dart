// The "Ask Agent" face that stays on every screen, as on the website. Drag it out of the way; tap to talk.
import 'package:flutter/material.dart';
import 'assistant_screen.dart';
import 'store.dart';
import 'theme.dart';

/// How many open screens do not want the face over them (the assistant itself, a call).
final orbHidden = ValueNotifier<int>(0);

/// Put on a screen that should not have the face over it.
mixin HidesOrb<T extends StatefulWidget> on State<T> {
  bool get hidesOrb => true;
  late final int hides = hidesOrb ? 1 : 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => orbHidden.value += hides);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) => orbHidden.value -= hides);
    super.dispose();
  }
}

/// Keeps the face inside the screen wherever it is dragged.
Offset keptOnScreen(Offset at, Size screen) => Offset(at.dx.clamp(4.0, screen.width - 62.0), at.dy.clamp(40.0, screen.height - 70.0));

class AgentOrb extends StatefulWidget {
  final AppStore store;
  final GlobalKey<NavigatorState> navigator;
  final Widget child;
  const AgentOrb({required this.store, required this.navigator, required this.child, super.key});
  @override
  State<AgentOrb> createState() => _AgentOrbState();
}

class _AgentOrbState extends State<AgentOrb> {
  Offset? at; // where it was dragged to

  void _open() {
    final client = widget.store.client;
    if (client == null) return;
    widget.navigator.currentState?.push(MaterialPageRoute(builder: (_) => Scaffold(backgroundColor: paper, body: AssistantScreen(client))));
  }

  Widget _eye() => Container(width: 9, height: 9, decoration: const BoxDecoration(color: Color(0xFF7DD3FC), shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0xFF38BDF8), blurRadius: 6)]));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([widget.store, orbHidden]),
        builder: (context, _) {
          final media = MediaQuery.of(context);
          final s = widget.store;
          final show = s.remote && s.me != null && s.client != null && orbHidden.value == 0 && media.viewInsets.bottom == 0;
          // bottom left to start with: the add buttons are on the right
          final spot = keptOnScreen(at ?? Offset(14, media.size.height - 168), media.size);
          return Stack(children: [
            widget.child,
            if (show)
              Positioned(
                left: spot.dx,
                top: spot.dy,
                child: Semantics(
                  button: true,
                  label: 'Ask Agent',
                  child: GestureDetector(
                    onTap: _open,
                    onPanUpdate: (d) => setState(() => at = keptOnScreen(spot + d.delta, media.size)),
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(color: const Color(0xFF15130F), shape: BoxShape.circle, border: Border.all(color: brand, width: 3), boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 4))]),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [_eye(), const SizedBox(width: 8), _eye()]),
                    ),
                  ),
                ),
              ),
          ]);
        },
      );
}
