import 'package:flutter/foundation.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/update/app_update.dart';
import 'package:to_do_task/core/update/code_push.dart';

/// The red dot on the settings gear and on "App updates": a new version
/// (Remote Config) or a downloaded patch (Shorebird) the user hasn't
/// looked at yet. Opening "App updates" clears it until the next one.
class UpdateBadge extends ChangeNotifier {
  UpdateBadge._() {
    AppUpdate.instance.addListener(notifyListeners);
    CodePush.instance.addListener(notifyListeners);
  }

  static final UpdateBadge instance = UpdateBadge._();

  static const _seenBuild = 'upd_seen_build';
  static const _seenPatch = 'upd_seen_patch';

  int get _build => SharedPrefHelper.instance.getInt(_seenBuild) ?? 0;
  int get _patch => SharedPrefHelper.instance.getInt(_seenPatch) ?? 0;

  bool get _newVersion {
    final up = AppUpdate.instance;
    return up.hasUpdate && up.latest > _build;
  }

  bool get _newPatch {
    final cp = CodePush.instance;
    return cp.ready && (cp.next ?? 0) > _patch;
  }

  bool get show => _newVersion || _newPatch;

  /// "App updates" was opened: hide the dot for what is there now.
  Future<void> seen() async {
    final h = SharedPrefHelper.instance;
    await h.setInt(_seenBuild, AppUpdate.instance.latest);
    final next = CodePush.instance.next;
    if (next != null) await h.setInt(_seenPatch, next);
    notifyListeners();
  }
}
