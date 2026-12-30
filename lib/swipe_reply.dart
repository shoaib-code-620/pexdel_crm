// Drag a message to the right to answer it: it follows the finger, shows an arrow, and springs back.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'theme.dart';

class SwipeToReply extends StatefulWidget {
  final VoidCallback onReply;
  final Widget child;
  const SwipeToReply({required this.onReply, required this.child, super.key});
  @override
  State<SwipeToReply> createState() => _SwipeState();
}

class _SwipeState extends State<SwipeToReply> {
  static const _enough = 56.0;
  double pulled = 0;
  bool holding = false;

  void _release() {
    final reply = pulled >= _enough;
    setState(() { pulled = 0; holding = false; });
    if (reply) widget.onReply();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => holding = true,
        onHorizontalDragUpdate: (d) {
          final next = (pulled + d.delta.dx).clamp(0.0, 90.0);
          if (next >= _enough && pulled < _enough) HapticFeedback.selectionClick();
          setState(() => pulled = next);
        },
        onHorizontalDragEnd: (_) => _release(),
        onHorizontalDragCancel: () => setState(() { pulled = 0; holding = false; }),
        child: SizedBox(
          width: double.infinity,
          child: Stack(children: [
            if (pulled > 8) Positioned(left: 4, top: 0, bottom: 0, child: Icon(Icons.reply, color: pulled >= _enough ? brand : Colors.black26)),
            AnimatedContainer(duration: holding ? Duration.zero : const Duration(milliseconds: 180), transform: Matrix4.translationValues(pulled, 0, 0), width: double.infinity, child: widget.child),
          ]),
        ),
      );
}
