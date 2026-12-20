import 'dart:async';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:to_do_task/core/holidays/holidays.dart';
import 'package:to_do_task/core/update/inbox.dart';

/// "A new update is ready" — driven by Firebase Remote Config, so you can
/// tell every user without a new APK:
///
///   Firebase console → Remote Config:
///     latest_build      newest build number (the +N in pubspec version)
///     min_build         builds below this MUST update (no "Later")
///     update_url        where the Update button goes (empty = Google Play)
///     update_notes_en   what's new (English)
///     update_notes_ar   what's new (Arabic)
///     announcement_en / announcement_ar   a short message on the home screen
///     patch_notes_en / patch_notes_ar     what's new in the latest patch
///     hijri_offset / hijri_month_offsets  moon-sighting fixes (holidays.dart)
///
/// Small Dart fixes reach users directly with Shorebird (code push);
/// this message is for bigger updates that need a new version.
class AppUpdate extends ChangeNotifier {
  AppUpdate._();

  static final AppUpdate instance = AppUpdate._();

  static const _skipKey = 'update_skip';

  PackageInfo? _info;
  int _latest = 0;
  int _min = 0;
  String _url = '';
  String _notesEn = '';
  String _notesAr = '';
  String _noteEn = '';
  String _patchEn = '';
  String _patchAr = '';
  String _noteAr = '';

  String get version => _info?.version ?? AppFirebase.appVersion;

  /// The +N of pubspec's version. APKs built with --split-per-abi add
  /// 1000 × the CPU type (e.g. 2001 for +1 on arm64), so that is removed.
  int get build => (int.tryParse(_info?.buildNumber ?? '') ?? 0) % 1000;
  int get latest => _latest;

  bool get hasUpdate => _latest > build;
  bool get mustUpdate => _min > build;

  /// "What's new" for a Shorebird patch (Remote Config patch_notes_en/ar).
  String patchNotes(bool ar) =>
      ar ? (_patchAr.isEmpty ? _patchEn : _patchAr) : _patchEn;

  String notes(bool ar) =>
      ar ? (_notesAr.isEmpty ? _notesEn : _notesAr) : _notesEn;

  String get storeUrl => _url.isNotEmpty
      ? _url
      : 'https://play.google.com/store/apps/details?id=${_info?.packageName ?? ''}';

  /// Asks Firebase for the newest values (at most every 5 minutes, unless
  /// [now]). Returns false when it can't (no internet…).
  Future<bool> check({bool now = false}) async {
    _info ??= await PackageInfo.fromPlatform();
    if (!AppFirebase.instance.isReady) return false;
    // Opening the app, coming back and opening the bell can happen within
    // seconds: one request is enough for all of them.
    final last = _lastFetch;
    if (_busy != null) return _busy!;
    if (now && last != null && DateTime.now().difference(last).inSeconds < 15) {
      return true;
    }
    return _busy = _fetch(now).whenComplete(() => _busy = null);
  }

  Future<bool>? _busy;
  DateTime? _lastFetch;

  Future<bool> _fetch(bool now) async {
    try {
      final rc = FirebaseRemoteConfig.instance;
      await rc.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval:
            now || kDebugMode ? Duration.zero : const Duration(minutes: 5),
      ));
      await rc.setDefaults(const {
        'latest_build': 0,
        'min_build': 0,
        'update_url': '',
        'update_notes_en': '',
        'update_notes_ar': '',
        'announcement_en': '',
        'announcement_ar': '',
        'patch_notes_en': '',
        'patch_notes_ar': '',
        'hijri_offset': 0,
        'hijri_month_offsets': '',
      });
      await rc.fetchAndActivate();
      _lastFetch = DateTime.now();
      _read(rc);
      _listen(rc);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Update check: $e');
      return false;
    }
  }

  void _read(FirebaseRemoteConfig rc) {
    _latest = rc.getInt('latest_build');
    _min = rc.getInt('min_build');
    _url = rc.getString('update_url').trim();
    _notesEn = rc.getString('update_notes_en').trim();
    _notesAr = rc.getString('update_notes_ar').trim();
    _noteEn = rc.getString('announcement_en').trim();
    _noteAr = rc.getString('announcement_ar').trim();
    _patchEn = rc.getString('patch_notes_en').trim();
    _patchAr = rc.getString('patch_notes_ar').trim();
    Inbox.instance.receive(_noteEn, _noteAr);
    Holidays.instance.readRemoteConfig();
  }

  StreamSubscription<RemoteConfigUpdate>? _live;

  /// Real-time: Firebase tells the open app as soon as you press Publish,
  /// so a new message reaches the bell in seconds (no button needed).
  void _listen(FirebaseRemoteConfig rc) {
    _live ??= rc.onConfigUpdated.listen((_) async {
      try {
        await rc.activate();
        _read(rc);
        notifyListeners();
      } catch (e) {
        debugPrint('Live config: $e');
      }
    }, onError: (Object e) => debugPrint('Live config: $e'));
  }

  /// Builds that are too old must update: the sheet opens by itself.
  bool get shouldAsk => mustUpdate;

  Future<void> later() => SharedPrefHelper.instance.setInt(_skipKey, _latest);
}
