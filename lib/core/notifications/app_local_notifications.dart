/// ─────────────────────────────────────────────────────────────
///  AppLocalNotifications: the IMPLEMENTATION of
///  [LocalNotificationService] using `flutter_local_notifications`.
/// ─────────────────────────────────────────────────────────────
///
/// To reuse in another app, copy the whole `notifications` folder, then:
///
/// 1) pubspec.yaml:
///      flutter_local_notifications: ^19.5.0
///      timezone: ^0.10.1
///      flutter_timezone: ^5.1.1
///
/// 2) android/app/build.gradle:
///      android { compileOptions { coreLibraryDesugaringEnabled true } }
///      dependencies {
///        coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'
///      }
///
/// 3) android/app/src/main/AndroidManifest.xml
///    inside <manifest>:
///      <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
///      <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
///    inside <application>:
///      <receiver android:exported="false"
///        android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
///      <receiver android:exported="false"
///        android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
///        <intent-filter>
///          <action android:name="android.intent.action.BOOT_COMPLETED"/>
///          <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
///        </intent-filter>
///      </receiver>
///
/// 4) Icons (android/app/src/main/res):
///      drawable/ic_notification.xml: the small icon. It MUST be white on a
///        transparent background, or Android shows a white square.
///      drawable-nodpi/notification_large.png: the colored app icon shown
///        beside the text.
///      raw/keep.xml: stops release builds from deleting these two files
///        (they are only used by name from Dart).
///
/// 5) Alarms and the "Done" button, in AndroidManifest.xml:
///    inside <manifest>:
///      <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
///      <uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT"/>
///    inside <application>:
///      <receiver android:exported="false"
///        android:name="com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver"/>
///    on the <activity>: android:showWhenLocked="true" android:turnScreenOn="true"
library;

import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'local_notification_service.dart';

class AppLocalNotifications implements LocalNotificationService {
  AppLocalNotifications._();

  /// One shared instance for the whole app.
  static final AppLocalNotifications instance = AppLocalNotifications._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _isReady = false;
  bool? _permissionGranted;

  /// Android saves a channel's sound settings the first time it is created,
  /// and they can't be changed later. To change them, use a new id (and the
  /// old channel is deleted in init()).
  static const String _channelId = 'task_reminders_v2';
  static const String _alarmChannelId = 'task_alarms_v1';
  static const List<String> _oldChannelIds = ['reminders'];

  /// Ids of the notification buttons. You get them in [NotificationTap].
  static const String doneAction = 'done';
  static const String stopAction = 'stop';
  static const String openAction = 'open';
  static const String snoozeAction = 'snooze';

  /// Extra button that opens the app to run the task's quick action.
  static AndroidNotificationAction? _openButton(String? label) => label == null
      ? null
      : AndroidNotificationAction(openAction, label, showsUserInterface: true);

  /// Button texts (the app sets them in the user's language).
  String doneLabel = 'Done';
  String stopLabel = 'Stop';
  String snoozeLabel = '15 min';

  /// "💤 15 min": the same reminder again later (Android shows at most
  /// three buttons).
  AndroidNotificationAction get _snoozeButton => AndroidNotificationAction(
        snoozeAction,
        '💤 $snoozeLabel',
        titleColor: const Color(0xFF5E5CE6),
      );

  final StreamController<NotificationTap> _taps =
      StreamController<NotificationTap>.broadcast();

  @override
  Stream<NotificationTap> get taps => _taps.stream;

  static NotificationTap _toTap(NotificationResponse r) =>
      NotificationTap(id: r.id ?? 0, payload: r.payload, actionId: r.actionId);

  /// A normal notification: the phone's notification sound.
  /// A plain message (no Done / snooze buttons); [number] is the count the
  /// app icon badge can show.
  NotificationDetails _messageDetails(int number) => NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Reminders',
          channelDescription: 'Task reminders',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.message,
          visibility: NotificationVisibility.public,
          icon: 'ic_notification',
          color: const Color(0xFF7B61FF),
          largeIcon: const DrawableResourceAndroidBitmap('notification_large'),
          number: number,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBadge: true,
          badgeNumber: number,
        ),
      );

  NotificationDetails _detailsWith([String? openLabel]) => NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Reminders', // channel name shown in phone settings
          channelDescription: 'Task reminders',
          importance: Importance.max,
          priority: Priority.max,
          playSound: true, // the phone's default notification sound
          enableVibration: true,
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.public,
          icon: 'ic_notification', // white, see step 4 above
          color: const Color(0xFF111111),
          largeIcon: const DrawableResourceAndroidBitmap('notification_large'),
          actions: [
            if (openLabel != null) _openButton(openLabel)!,
            _snoozeButton,
            AndroidNotificationAction(
              doneAction,
              '\u2003✓  $doneLabel\u2003',
              titleColor: const Color(0xFF2E7D32),
            ),
          ],
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBadge: true,
        ),
      );

  /// An alarm: the phone's alarm sound, rings again and again until the
  /// user taps Stop / Done (max 10 minutes), and opens on the lock screen.
  NotificationDetails _alarmDetailsWith([String? openLabel]) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          _alarmChannelId,
          'Alarms',
          channelDescription: 'Tasks that ring like an alarm clock',
          importance: Importance.max,
          priority: Priority.max,
          playSound: true,
          sound: const UriAndroidNotificationSound(
              'content://settings/system/alarm_alert'),
          audioAttributesUsage: AudioAttributesUsage.alarm,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 800, 400, 800, 400, 800]),
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
          fullScreenIntent: true,
          ongoing: true,
          autoCancel: true,
          timeoutAfter: 10 * 60 * 1000,
          // FLAG_INSISTENT: the sound repeats until the alarm is stopped.
          additionalFlags: Int32List.fromList([4]),
          icon: 'ic_notification',
          color: const Color(0xFF111111),
          largeIcon: const DrawableResourceAndroidBitmap('notification_large'),
          // Android sets the gap between buttons, so make them easy to
          // tell apart: red Stop, green Done, a little wider (em spaces).
          actions: [
            // Three buttons fit: the quick action replaces Stop (any
            // button silences the alarm).
            if (openLabel != null)
              _openButton(openLabel)!
            else
              AndroidNotificationAction(
                stopAction,
                '\u2003✕  $stopLabel\u2003',
                titleColor: const Color(0xFFE53935),
              ),
            _snoozeButton,
            AndroidNotificationAction(
              doneAction,
              '\u2003✓  $doneLabel\u2003',
              titleColor: const Color(0xFF2E7D32),
            ),
          ],
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          interruptionLevel: InterruptionLevel.timeSensitive,
        ),
      );

  /// [onBackgroundTap] runs when a notification button is tapped while the
  /// app is closed. It must be a top-level function marked
  /// `@pragma('vm:entry-point')`.
  @override
  Future<void> init({
    void Function(NotificationResponse)? onBackgroundTap,
  }) async {
    if (kIsWeb || _isReady) return;

    // Time zones: needed so "8:00 PM" means 8:00 PM on the user's phone.
    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (e) {
      debugPrint('Could not read time zone, using UTC: $e');
    }

    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        // Don't ask on iOS at startup; we ask in requestPermission().
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) => _taps.add(_toTap(r)),
      onDidReceiveBackgroundNotificationResponse: onBackgroundTap,
    );
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    for (final old in _oldChannelIds) {
      await android?.deleteNotificationChannel(old);
    }
    _isReady = true;
  }

  @override
  Future<bool> requestPermission() async {
    if (!_isReady) return false;
    if (_permissionGranted != null) return _permissionGranted!;

    bool granted = true;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      granted = await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      granted = await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return _permissionGranted = granted;
  }

  @override
  Future<NotificationTap?> launchPayload() async {
    if (!_isReady) return null;
    final details = await _plugin.getNotificationAppLaunchDetails();
    final r = details?.notificationResponse;
    if (details?.didNotificationLaunchApp != true || r == null) return null;
    return _toTap(r);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> requestAlarmPermission() async {
    if (!_isReady) return false;
    final android = _android;
    if (android == null) return true;
    final exact = (await android.canScheduleExactNotifications() ?? false) ||
        (await android.requestExactAlarmsPermission() ?? false);
    // Android 14+: without this, an alarm is only a small pop-up (two
    // buttons the phone draws touching) instead of Taskly's own big alarm
    // screen. Opens the setting only if it's off, once per app start.
    if (!_askedFullScreen) {
      _askedFullScreen = true;
      try {
        await android.requestFullScreenIntentPermission();
      } catch (e) {
        debugPrint('Full screen permission: $e');
      }
    }
    return exact;
  }

  bool _askedFullScreen = false;

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    String? payload,
    int number = 1,
  }) async {
    if (!_isReady) return;
    await requestPermission();
    await _plugin.show(id, title, body, _messageDetails(number),
        payload: payload);
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime dateTime,
    bool everyDay = false,
    ReminderRepeat repeat = ReminderRepeat.none,
    bool alarm = false,
    String? payload,
    String? openLabel,
  }) async {
    if (!_isReady) return;
    if (everyDay) repeat = ReminderRepeat.daily;
    final now = DateTime.now();
    var first = dateTime;
    if (repeat == ReminderRepeat.daily) {
      // First time: the next moment with that hour and minute.
      first = DateTime(now.year, now.month, now.day, first.hour, first.minute);
      if (!first.isAfter(now)) first = first.add(const Duration(days: 1));
      if (first.isBefore(dateTime)) {
        // Starts on a later day (e.g. "from tomorrow").
        first = DateTime(dateTime.year, dateTime.month, dateTime.day,
            dateTime.hour, dateTime.minute);
      }
    } else if (!dateTime.isAfter(now)) {
      return;
    }
    await requestPermission();
    // Alarms ring exactly on time when the phone allows it. "Inexact"
    // needs no special permission, but may be a few minutes late.
    // Exact when allowed, for every reminder: battery savers (Realme,
    // Xiaomi…) may delay an inexact one by an hour or drop it.
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(first, tz.local),
      alarm ? _alarmDetailsWith(openLabel) : _detailsWith(openLabel),
      payload: payload,
      androidScheduleMode: !exact
          ? AndroidScheduleMode.inexactAllowWhileIdle
          : alarm
              ? AndroidScheduleMode.alarmClock
              : AndroidScheduleMode.exactAllowWhileIdle,
      // Repeat every day at the same hour and minute.
      matchDateTimeComponents: switch (repeat) {
        ReminderRepeat.daily => DateTimeComponents.time,
        ReminderRepeat.weekly => DateTimeComponents.dayOfWeekAndTime,
        ReminderRepeat.monthly => DateTimeComponents.dayOfMonthAndTime,
        ReminderRepeat.none => null,
      },
    );
  }

  @override
  Future<void> scheduleMessage({
    required int id,
    required String title,
    required String body,
    required DateTime dateTime,
    String? payload,
  }) async {
    if (!_isReady || !dateTime.isAfter(DateTime.now())) return;
    // Exact when allowed: phones that save battery hard (Realme, Xiaomi…)
    // may delay an inexact alarm by hours or drop it.
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(dateTime, tz.local),
      _messageDetails(1),
      payload: payload,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(int id) async {
    if (!_isReady) return;
    await _plugin.cancel(id);
  }

  @override
  Future<void> cancelAll() async {
    if (!_isReady) return;
    await _plugin.cancelAll();
  }
}
