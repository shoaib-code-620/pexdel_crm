import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Local (on-phone) reminders: a clock-in nudge before shift start and a "break is over" alert.
/// These work without the backend. Server push (FCM) comes later.
class Reminders {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _clockInId = 1, _breakId = 2;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails('reminders', 'Reminders', channelDescription: 'Clock-in and break reminders', importance: Importance.high, priority: Priority.high),
    iOS: DarwinNotificationDetails(),
  );

  static Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Karachi'));
    await _p.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher'), iOS: DarwinInitializationSettings(), windows: WindowsInitializationSettings(appName: 'SIS', appUserModelId: 'Sis.Crm.Desktop', guid: '7b0f3c2e-6a1d-4e58-9c43-2f5b8d1a9e07')));
    _ready = true;
  }

  /// Show a notification right now (used for pushes that arrive while the app is open).
  static Future<void> show(String title, String body) async {
    await init();
    await _p.show(id: DateTime.now().millisecondsSinceEpoch ~/ 1000 % 100000 + 100, title: title, body: body, notificationDetails: _details);
  }

  /// Ask for notification permission (Android 13+, iOS). Returns whether it was granted.
  static Future<bool> allow() async {
    await init();
    final a = await _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    final i = await _p.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, sound: true);
    return (a ?? i ?? true);
  }

  /// Every day [minutesBefore] minutes before [shiftStart] ("HH:mm").
  static Future<void> scheduleClockIn(String shiftStart, {int minutesBefore = 10}) async {
    await init();
    final parts = shiftStart.split(':');
    final mins = (int.tryParse(parts[0]) ?? 10) * 60 + (parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0) - minutesBefore;
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, (mins ~/ 60) % 24, mins % 60);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _p.zonedSchedule(
      id: _clockInId,
      title: 'Shift starts soon',
      body: 'Open SIS and clock in.',
      scheduledDate: at,
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> cancelClockIn() async {
    await init();
    await _p.cancel(id: _clockInId);
  }

  /// Fires when the allowed break time is used up.
  static Future<void> scheduleBreakOver(int minutes) async {
    await init();
    await _p.zonedSchedule(
      id: _breakId,
      title: 'Break time is over',
      body: 'Your $minutes minute break has ended. Time to get back.',
      scheduledDate: tz.TZDateTime.now(tz.local).add(Duration(minutes: minutes)),
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  static Future<void> cancelBreakOver() async {
    await init();
    await _p.cancel(id: _breakId);
  }
}
