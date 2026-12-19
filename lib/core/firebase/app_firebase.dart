import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Firebase in Taskly: crash reports, simple usage events, and the
/// feedback / complaint box. No sign-in.
///
/// Setup (done): android/app/google-services.json, the Google Services
/// and Crashlytics plugins in android/settings.gradle + app/build.gradle,
/// and the Firestore rules in firebase/firestore.rules.
///
/// If Firebase can't start (no internet the first time, iOS without its
/// config file…), the app works the same, just without these extras.
class AppFirebase {
  AppFirebase._();

  static final AppFirebase instance = AppFirebase._();

  bool _ready = false;
  bool get isReady => _ready;

  /// App version sent with feedback (keep in step with pubspec.yaml).
  static const String appVersion = '1.1.0';

  Future<void> init() async {
    if (kIsWeb || !Platform.isAndroid) return; // iOS: no config file yet
    try {
      await Firebase.initializeApp();
      _ready = true;
      setProp('app_version', appVersion);
      // Crashes and errors go to Crashlytics (not while developing).
      await FirebaseCrashlytics.instance
          .setCrashlyticsCollectionEnabled(!kDebugMode);
      FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    } catch (e) {
      debugPrint('Firebase not started: $e');
    }
  }

  /// A fact about this phone shown as a column in Analytics, e.g.
  /// app_patch = "8". Never throws.
  void setProp(String name, String value) {
    if (!_ready) return;
    unawaited(FirebaseAnalytics.instance
        .setUserProperty(name: name, value: value)
        .catchError((_) {}));
  }

  /// A page or sheet the user opened (Analytics → Pages and screens).
  void screen(String name) {
    if (!_ready) return;
    unawaited(FirebaseAnalytics.instance
        .logScreenView(screenName: name, screenClass: name)
        .catchError((_) {}));
  }

  /// A usage event, e.g. "task_added". Never throws.
  void log(String name, [Map<String, Object>? params]) {
    if (!_ready) return;
    unawaited(FirebaseAnalytics.instance
        .logEvent(name: name, parameters: params)
        .catchError((_) {}));
  }

  /// Sends a complaint / idea / bug report to Firestore ("feedback").
  /// Read them at: Firebase console → Firestore Database → feedback.
  /// [photo] is a small JPEG (sent inside the message, max ~400 KB).
  /// Throws when it can't be sent.
  Future<void> sendFeedback({
    required String kind,
    required int mood,
    required String message,
    String contact = '',
    Uint8List? photo,
    String lang = 'en',
  }) async {
    if (!_ready) throw StateError('Firebase not ready');
    await FirebaseFirestore.instance.collection('feedback').add({
      'kind': kind,
      'mood': mood,
      'message': message,
      'contact': contact,
      if (photo != null) 'photo': base64Encode(photo),
      'lang': lang,
      'app': appVersion,
      'os': '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      'createdAt': FieldValue.serverTimestamp(),
    }).timeout(const Duration(seconds: 20));
  }
}
