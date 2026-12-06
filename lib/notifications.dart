import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'awareness.dart';
import 'coach.dart';
import 'models.dart';
import 'store.dart';

/// Daily reminder. Instead of one repeating alarm we schedule the next 14 days as
/// individual notifications and re-plan them whenever data changes. That lets us
/// (a) skip today once everything is logged and (b) name what's still pending.
class Reminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static Future<void> _queue = Future.value();
  static const _days = 7;
  static const _baseId = 100;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'daily_reminder',
      'Daily reminder',
      channelDescription: 'A nudge to log your habits',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );


  static Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Reminders.init failed: $e');
    }
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<bool> requestPermission() async {
    try {
      final ok = await _android?.requestNotificationsPermission() ?? false;
      // Exact alarms: granted automatically via USE_EXACT_ALARM on Android 13+;
      // on Android 12 this opens the "Alarms & reminders" setting if needed.
      if (await _android?.canScheduleExactNotifications() == false) {
        await _android?.requestExactAlarmsPermission();
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  /// "Alarm clock" scheduling when the phone allows exact alarms: battery savers on
  /// Xiaomi, Oppo, Realme, Vivo and Samsung phones leave these alone, unlike regular
  /// exact alarms. (Android shows a small alarm icon in the status bar for the next one.)
  static Future<AndroidScheduleMode> _mode() async {
    try {
      if (await _android?.canScheduleExactNotifications() ?? false) return AndroidScheduleMode.alarmClock;
    } catch (_) {}
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// Schedules a real reminder one minute from now, the same way daily ones are.
  static Future<bool> testInOneMinute(String petName) async {
    if (!_ready) return false;
    try {
      await _plugin.zonedSchedule(
        2,
        '⌚ Hero Time test reminder',
        'Scheduled reminders work on this phone, $petName.',
        tz.TZDateTime.from(DateTime.now().add(const Duration(minutes: 1)), tz.UTC),
        _details,
        androidScheduleMode: await _mode(),
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
      return true;
    } catch (e) {
      debugPrint('Reminders.testInOneMinute failed: $e');
      return false;
    }
  }

  static Future<void> showTest(String petName) async {
    if (!_ready) return;
    await _plugin.show(1, '⌚ Hero Time is online', 'Reminders are working, $petName. See you later.', _details);
  }

  /// Serialised so rapid edits don't interleave cancel/schedule calls.
  static void reschedule(AppStore s) {
    _queue = _queue.then((_) => _plan(s)).catchError((Object e) {
      debugPrint('Reminders.reschedule failed: $e');
    });
  }

  static Future<void> _plan(AppStore s) async {
    if (!_ready) return;
    // Clear both the old single daily reminder (100-113) and the new 3-a-day ones.
    for (var id = _baseId; id < _baseId + _days * 3 + 14; id++) {
      await _plugin.cancel(id);
    }
    final st = s.settings;
    if (!st.reminderOn || s.habits.isEmpty) return;

    final mode = await _mode();
    final now = DateTime.now();
    for (var i = 0; i < _days; i++) {
      // Claude writes each day's three reminders (see Coach). The built-in lines are
      // only used before the first AI brief arrives, e.g. no API key yet.
      final day = DateTime(now.year, now.month, now.day + i);
      final texts = Coach.brief.value?.remindersFor(dayKey(day)) ??
          Awareness(s, salt: dayKey(day)).reminders(forToday: i == 0);
      for (var slot = 0; slot < 3; slot++) {
        final sl = st.slots[slot];
        if (!sl.on) continue;
        final at = DateTime(day.year, day.month, day.day, sl.hour, sl.minute);
        if (!at.isAfter(now)) continue;
        if (slot == 2 && i == 0 && st.skipIfLogged && s.pendingToday.isEmpty) continue;
        final t = texts[slot];
        await _plugin.zonedSchedule(
          _baseId + i * 3 + slot,
          t.title,
          t.body,
          // The absolute instant is correct in UTC, so no timezone lookup is needed.
          tz.TZDateTime.from(at, tz.UTC),
          NotificationDetails(
            android: AndroidNotificationDetails(
              'daily_reminder',
              'Daily reminder',
              channelDescription: 'Morning brief, midday check and night verdict',
              importance: Importance.high,
              priority: Priority.high,
              styleInformation: BigTextStyleInformation(t.body),
            ),
          ),
          androidScheduleMode: mode,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    }
  }
}
