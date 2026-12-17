import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/home_widget/app_home_widget.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/notifications/app_local_notifications.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';

/// Work that runs while the app is closed:
///  * a check box on the home screen widget was tapped,
///  * the "Done" button of a reminder was tapped.
///
/// Android starts a small hidden copy of the app for this, so these
/// functions must be top-level and marked `@pragma('vm:entry-point')`.

/// Home screen widget buttons:
///  * `taskly://done?id=…`   the circle: mark done
///  * `taskly://delete?id=…` the ×: delete
///  * `taskly://add?title=…` the quick-add box
@pragma('vm:entry-point')
Future<void> homeWidgetBackground(Uri? uri) async {
  if (uri == null) return;
  final id = uri.queryParameters['id'];
  switch (uri.host) {
    case AppHomeWidget.doneHost when id != null:
      await completeTaskInBackground(id);
    case AppHomeWidget.deleteHost when id != null:
      final cubit = await _openTasks();
      cubit.removeTask(id);
      await cubit.flush();
      await cubit.close();
    case AppHomeWidget.addHost:
      final title = uri.queryParameters['title']?.trim() ?? '';
      if (title.isEmpty) return;
      // Save the task first (the widget then lists it), and only then
      // drop the "just added" copy: the row never disappears for a moment.
      final cubit = await _openTasks();
      cubit.addTask(title);
      await cubit.flush();
      await AppHomeWidget.instance.clearPendingAdd(title);
      await cubit.close();
  }
}

/// Notification button: the payload is the task id.
@pragma('vm:entry-point')
void notificationBackground(NotificationResponse response) {
  final id = response.payload;
  if (id == null) return;
  switch (response.actionId) {
    case AppLocalNotifications.doneAction:
      completeTaskInBackground(id);
    case AppLocalNotifications.snoozeAction:
      snoozeInBackground(id);
    default:
      return; // "Stop" only silences the alarm (Android already did that).
  }
}

/// "💤 15 min": the same reminder again in 15 minutes.
Future<void> snoozeInBackground(String payload) async {
  final cubit = await _openTasks();
  await cubit.snoozeReminder(payload);
  await cubit.close();
}

/// Loads the saved tasks, marks one done (or one checklist step, for a
/// "taskId#stepId" payload), saves, and updates the widget and reminders.
Future<void> completeTaskInBackground(String payload) async {
  final cubit = await _openTasks();
  final found = cubit.fromPayload(payload);
  if (found?.step != null) {
    await cubit.completeSubtask(found!.task.id, found.step!.id);
  } else if (found != null) {
    await cubit.completeTask(found.task.id);
  }
  await cubit.close();
}

/// Starts what the task code needs in the background and loads the tasks.
Future<AddTaskCubit> _openTasks() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await SharedPrefHelper.init();
  await SharedPrefHelper.reload();
  await AppLocalNotifications.instance
      .init(onBackgroundTap: notificationBackground);
  await initializeDateFormatting();

  final cubit = AddTaskCubit()..loadTasks();
  final lang = SharedPrefHelper.instance.getString('language') ??
      WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  cubit.strings = AppStrings(lang == 'ar');
  return cubit;
}
