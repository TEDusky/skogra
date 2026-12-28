import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../scene/palette.dart';

/// The end of a session while the app is away: one notification
/// (docs/main/main-timer.md). The one place that knows about notifications,
/// so the rest of the app stays the same on every platform, and tests can
/// do without.
abstract class SessionAlarm {
  /// Asks for leave to notify: the first time only.
  Future<void> askOnce();

  /// The notification at [at], in place of any earlier one.
  Future<void> set(DateTime at, {String? intention});

  /// No notification: none to come, none showing.
  Future<void> clear();
}

/// Where notifications cannot be had: nothing happens.
class NoAlarm implements SessionAlarm {
  const NoAlarm();

  @override
  Future<void> askOnce() async {}

  @override
  Future<void> set(DateTime at, {String? intention}) async {}

  @override
  Future<void> clear() async {}
}

/// On the phone, with flutter_local_notifications.
class LocalSessionAlarm implements SessionAlarm {
  LocalSessionAlarm._(this._plugin, this._prefs);

  final FlutterLocalNotificationsPlugin _plugin;
  final SharedPreferences _prefs;

  static const _id = 1;
  static const _askedKey = 'askedToNotify';

  /// Ready to use, or [NoAlarm] if the platform has no notifications.
  static Future<SessionAlarm> open() async {
    try {
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_light'),
        ),
      );
      return LocalSessionAlarm._(plugin, await SharedPreferences.getInstance());
    } catch (e) {
      debugPrint('no notifications: $e');
      return const NoAlarm();
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Heads-up, with the same two long buzzes as in the app. A channel's
  /// sound and buzz are fixed once it exists: change the id to change them.
  static final _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'session-end',
      'End of a session',
      channelDescription: 'When the time is up while Skogsra is not open.',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.alarm,
      vibrationPattern: Int64List.fromList([0, 450, 220, 450]),
      color: Pal.hold,
    ),
  );

  @override
  Future<void> askOnce() async {
    if (_prefs.getBool(_askedKey) ?? false) return;
    await _prefs.setBool(_askedKey, true);
    try {
      await _android?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('notification permission: $e');
    }
  }

  @override
  Future<void> set(DateTime at, {String? intention}) async {
    // Too close to be worth it: the app sees it in a moment anyway.
    if (!at.isAfter(DateTime.now().add(const Duration(seconds: 1)))) return;
    try {
      // Exact if Android allows it; otherwise it may come a few minutes late.
      final exact = await _android?.canScheduleExactNotifications() ?? false;
      await _plugin.zonedSchedule(
        id: _id,
        scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'Time is up',
        body: intention ?? 'Did you finish something?',
      );
    } catch (e) {
      debugPrint('notification not set: $e');
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _plugin.cancel(id: _id);
    } catch (e) {
      debugPrint('notification not cleared: $e');
    }
  }
}
