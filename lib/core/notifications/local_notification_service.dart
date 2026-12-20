/// ─────────────────────────────────────────────────────────────
///  LocalNotificationService: the INTERFACE (the "contract").
/// ─────────────────────────────────────────────────────────────
///
/// Your app code only talks to this interface. It doesn't know
/// which package shows the notification. That means:
///   • you can copy this folder into any other Flutter app,
///   • you can swap the package later without touching app code,
///   • in tests you can pass a fake that does nothing.
///
/// HOW TO USE (3 steps)
///
///   1) In main(), before runApp:
///        await AppLocalNotifications.instance.init();
///
///   2) Anywhere in the app:
///        final LocalNotificationService notifications =
///            AppLocalNotifications.instance;
///
///        // show right now
///        await notifications.showNow(
///          id: 1, title: 'Hello', body: 'This shows immediately');
///
///        // show later
///        await notifications.schedule(
///          id: 2, title: 'Reminder', body: 'Drink water',
///          dateTime: DateTime.now().add(const Duration(hours: 1)));
///
///        // show every day at 8:00 (until cancelled)
///        await notifications.schedule(
///          id: 3, title: 'Daily', body: 'Read 10 pages',
///          dateTime: DateTime(2026, 1, 1, 8, 0), everyDay: true);
///
///        // remove it
///        await notifications.cancel(2);
///
///   3) Android setup (once per app): see the comment at the top of
///      app_local_notifications.dart.
///
/// The `id` is your own number. Use the same id to replace or cancel
/// a notification. Two notifications with the same id replace each other.
/// How a scheduled notification repeats.
enum ReminderRepeat { none, daily, weekly, monthly }

abstract interface class LocalNotificationService {
  /// Prepare the plugin and time zones. Call once in main().
  Future<void> init();

  /// Ask the user for permission (Android 13+ and iOS).
  /// Returns true if notifications are allowed.
  Future<bool> requestPermission();

  /// Show a message notification now (no buttons). [payload] comes back
  /// in [taps]; [number] is the count for the app icon badge.
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    String? payload,
    int number = 1,
  });

  /// Show a notification at [dateTime]. Ignored if the time is in the past.
  ///
  /// With [everyDay], it shows every day at the time of [dateTime]
  /// (only the hour and minute matter), until you cancel it.
  ///
  /// [repeat] weekly / monthly: shows first at [dateTime], then on the
  /// same weekday / day of the month at that time.
  ///
  /// With [alarm], it rings like an alarm clock: alarm sound, keeps
  /// ringing until the user stops it, and shows on the lock screen.
  ///
  /// [openLabel]: adds a button that opens the app (its [NotificationTap]
  /// has the action id "open"), e.g. "📞 Call Dr. Ahmed".
  ///
  /// [payload] is your own text. You get it back in [taps] / [launchPayload]
  /// when the user taps the notification (or its "Done" button).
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
  });

  /// A plain message at [dateTime] (no Done / Snooze buttons), e.g.
  /// "Eid al-Fitr tomorrow". Ignored if the time is in the past.
  Future<void> scheduleMessage({
    required int id,
    required String title,
    required String body,
    required DateTime dateTime,
    String? payload,
  });

  /// Taps on notifications while the app is running.
  Stream<NotificationTap> get taps;

  /// The notification that opened the app, or null.
  Future<NotificationTap?> launchPayload();

  /// Alarms need extra permissions on Android 12+ (exact time, full screen).
  /// May open a settings page. Returns true when alarms can ring on time.
  Future<bool> requestAlarmPermission();

  /// Remove one notification (shown or scheduled).
  Future<void> cancel(int id);

  /// Remove all notifications of this app.
  Future<void> cancelAll();
}

/// A tap on a notification: which one, its payload, and the button
/// ([actionId] is null for a tap on the notification itself).
class NotificationTap {
  const NotificationTap({required this.id, this.payload, this.actionId});

  final int id;
  final String? payload;
  final String? actionId;
}
