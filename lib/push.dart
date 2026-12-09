import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'api/api_service.dart';
import 'reminders.dart';

/// Background/terminated messages with a `notification` block are shown by the system itself.
/// This handler only exists so data-only messages do not crash the isolate.
@pragma('vm:entry-point')
Future<void> pushBackgroundHandler(RemoteMessage m) async {
  await Firebase.initializeApp();
}

/// Firebase Cloud Messaging: registers this phone with the backend (POST /devices),
/// shows pushes that arrive while the app is open, and unregisters at sign out.
class Push {
  static bool _ready = false;
  static String? _token;
  static StreamSubscription<String>? _refreshSub;

  /// Call once at startup. Safe if Firebase is not configured: push is then simply off.
  static Future<void> init({VoidCallback? onMessage, VoidCallback? onOpened}) async {
    if (_ready) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
      FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n != null) Reminders.show(n.title ?? 'SIS CRM', n.body ?? '').catchError((_) {});
        onMessage?.call();
      });
      FirebaseMessaging.onMessageOpenedApp.listen((_) {
        onMessage?.call();
        onOpened?.call();
      });
      final first = await FirebaseMessaging.instance.getInitialMessage();
      if (first != null) onOpened?.call();
      _ready = true;
    } catch (e) {
      debugPrint('Push disabled: $e');
    }
  }

  /// After sign in: ask permission, get the token, give it to the backend, keep it fresh.
  static Future<void> register(ApiService api) async {
    if (!_ready) return;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      _token = await FirebaseMessaging.instance.getToken();
      if (_token != null) {
        debugPrint('FCM token: $_token');
        await api.registerDevice(_token!, defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android');
      }
      await _refreshSub?.cancel();
      _refreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((t) {
        _token = t;
        api.registerDevice(t, defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android').catchError((_) {});
      });
    } catch (e) {
      debugPrint('Push register failed: $e');
    }
  }

  /// Before sign out (while the token still works): stop pushes to this phone.
  static Future<void> unregister(ApiService api) async {
    final t = _token;
    _token = null;
    await _refreshSub?.cancel();
    _refreshSub = null;
    if (t != null) {
      try {
        await api.unregisterDevice(t);
      } catch (_) {}
    }
  }
}
