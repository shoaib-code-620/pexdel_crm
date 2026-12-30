import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'store.dart';
import 'theme.dart';

final _auth = LocalAuthentication();

/// Can this phone ask for a fingerprint, face or screen lock?
Future<bool> lockAvailable() async {
  try {
    return await _auth.isDeviceSupported();
  } catch (_) {
    return false;
  }
}

Future<bool> askUnlock(String reason) async {
  try {
    return await _auth.authenticate(localizedReason: reason);
  } catch (_) {
    return false;
  }
}

/// Covers the app with an unlock screen when App lock is on: at launch and after 30 seconds in the background.
class LockGate extends StatefulWidget {
  final AppStore store;
  final Widget child;
  const LockGate({required this.store, required this.child, super.key});
  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  late bool locked = widget.store.appLock && widget.store.me != null;
  DateTime? _left;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(_changed);
    if (locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    // signed out or lock switched off: nothing to protect
    if (locked && (!widget.store.appLock || widget.store.me == null) && mounted) setState(() => locked = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_asking) return; // the system prompt itself pauses the app
    if (state == AppLifecycleState.paused) _left = DateTime.now();
    if (state == AppLifecycleState.resumed && widget.store.appLock && widget.store.me != null) {
      final away = _left == null ? Duration.zero : DateTime.now().difference(_left!);
      if (away > const Duration(seconds: 30) && !locked) {
        setState(() => locked = true);
        _unlock();
      }
    }
  }

  Future<void> _unlock() async {
    if (_asking) return;
    _asking = true;
    final ok = await askUnlock('Unlock SIS');
    _asking = false;
    if (ok && mounted) setState(() => locked = false);
  }

  @override
  Widget build(BuildContext context) {
    // the app stays alive underneath, so a call still rings and a running one is not cut off
    return Stack(textDirection: TextDirection.ltr, fit: StackFit.expand, children: [
      Offstage(offstage: locked, child: widget.child),
      if (locked) _cover(),
    ]);
  }

  Widget _cover() {
    return Material(
      color: paper,
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_outline_rounded, size: 52, color: ink),
          const SizedBox(height: 14),
          const Text('SIS is locked', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink, decoration: TextDecoration.none)),
          const SizedBox(height: 18),
          FilledButton(onPressed: _unlock, child: const Text('Unlock')),
          TextButton(onPressed: () => widget.store.logout(), child: const Text('Sign out instead', style: TextStyle(color: ink))),
        ]),
      ),
    );
  }
}
