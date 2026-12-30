// The sound of a call: the phone's ringtone when one comes in, the "calling" tone while waiting for an answer.
// Android only for now; elsewhere this does nothing.
import 'package:flutter/services.dart';

class Ring {
  static const _channel = MethodChannel('sis/ring');
  static Future<void> _do(String what) async {
    try {
      await _channel.invokeMethod(what);
    } catch (_) {
      // no ringer on this platform
    }
  }

  static Future<void> incoming() => _do('ring');
  static Future<void> calling() => _do('ringback');
  static Future<void> stop() => _do('stop');
}
