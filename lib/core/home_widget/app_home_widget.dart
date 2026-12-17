import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import 'home_widget_service.dart';

/// [HomeWidgetService] built on the `home_widget` package.
///
/// Android setup (already done in this app):
///  * android/app/src/main/kotlin/.../TasklyWidgetProvider.kt: draws the data
///  * android/app/src/main/res/layout/taskly_widget.xml: the layout
///  * android/app/src/main/res/xml/taskly_widget_info.xml: size and preview
///  * a <receiver> for TasklyWidgetProvider in AndroidManifest.xml
///
/// The keys below must match the ones read in TasklyWidgetProvider.kt.
class AppHomeWidget implements HomeWidgetService {
  AppHomeWidget._();

  static final AppHomeWidget instance = AppHomeWidget._();

  /// Class name of the Android AppWidgetProvider.
  static const String androidProvider = 'TasklyWidgetProvider';

  /// Link sent by the widget's "+" button.
  static final Uri addTaskUri = Uri.parse('taskly://add');

  /// Link sent (in the background) by a row's check box:
  /// `taskly://done?id=<task id>`.
  static const String doneHost = 'done';

  /// `taskly://delete?id=<task id>`: the row's × button.
  static const String deleteHost = 'delete';

  /// `taskly://add?title=<text>`: sent by the widget's quick-add box.
  static const String addHost = 'add';

  /// The quick-add box shows a new task in the widget at once (key
  /// "adding", one title per line). Once it is saved, drop it from there.
  Future<void> clearPendingAdd(String title) async {
    if (!_supported) return;
    try {
      final raw = await HomeWidget.getWidgetData<String>('adding') ?? '';
      final lines = raw.split('\n');
      lines.remove(title);
      await HomeWidget.saveWidgetData('adding', lines.join('\n'));
    } catch (_) {}
  }

  /// Runs [callback] in the background when a widget check box is tapped,
  /// even when the app is closed. [callback] must be a top-level function
  /// marked `@pragma('vm:entry-point')`.
  Future<void> onBackgroundClick(Future<void> Function(Uri?) callback) async {
    if (!_supported) return;
    try {
      await HomeWidget.registerInteractivityCallback(callback);
    } catch (e) {
      debugPrint('Home widget callback: $e');
    }
  }

  /// Can this phone add the widget from inside the app? (Android 8+ and
  /// most launchers.)
  Future<bool> canPin() async {
    if (!_supported) return false;
    try {
      return await HomeWidget.isRequestPinWidgetSupported() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Shows the phone's "Add widget to home screen?" box.
  Future<void> pin() async {
    if (!_supported) return;
    try {
      await HomeWidget.requestPinWidget(androidName: androidProvider);
    } catch (e) {
      debugPrint('Pin widget: $e');
    }
  }

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<Uri?> launchedWith() async {
    if (!_supported) return null;
    try {
      return await HomeWidget.initiallyLaunchedFromHomeWidget();
    } catch (_) {
      return null;
    }
  }

  @override
  Stream<Uri?> get clicks =>
      _supported ? HomeWidget.widgetClicked : const Stream.empty();

  @override
  Future<void> show(HomeWidgetData data) async {
    // Home screen widgets exist only on Android here (iOS needs Xcode).
    if (!_supported) return;
    try {
      Map<String, Object> row(HomeWidgetRow r) => {
            'id': r.id,
            'title': r.title,
            'time': r.time,
            'late': r.isLate,
          };
      // Everything in ONE value, so the widget never reads half old and
      // half new rows (TasklyWidgetProvider.kt reads "data_json").
      final json = jsonEncode({
        'title': data.title,
        'subtitle': data.subtitle,
        'empty': data.emptyText,
        'more': data.moreText,
        'date': data.date,
        'progress': (data.progress * 100).round(),
        'progressText': data.progressText,
        'upcomingTitle': data.upcomingTitle,
        'rows': [for (final r in data.rows.take(HomeWidgetData.maxRows)) row(r)],
        'upcoming': [for (final r in data.upcoming) row(r)],
      });
      await HomeWidget.saveWidgetData('data_json', json);
      await HomeWidget.updateWidget(androidName: androidProvider);
    } catch (e) {
      // Never let the widget break the app (e.g. in tests).
      debugPrint('Home widget update failed: $e');
    }
  }
}
