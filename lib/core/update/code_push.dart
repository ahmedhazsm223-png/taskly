import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

/// Instant updates with Shorebird: you run `shorebird patch android`, the
/// app downloads the patch by itself, and a restart puts it in place.
/// Works only in builds made with `shorebird release` (not debug).
class CodePush extends ChangeNotifier {
  CodePush._();

  static final CodePush instance = CodePush._();

  static const _channel = MethodChannel('taskly/launcher');

  final _updater = ShorebirdUpdater();

  bool get available => _updater.isAvailable;

  /// The patch running now (null = the original release).
  int? patch;

  /// A newer patch is downloaded: restart to use it.
  bool ready = false;

  /// The number of the downloaded patch waiting for a restart.
  int? next;

  bool checking = false;

  /// Looks for a new patch and downloads it. Returns true when one is
  /// ready after a restart.
  Future<bool> check() async {
    if (!available || checking) return ready;
    checking = true;
    notifyListeners();
    try {
      patch = (await _updater.readCurrentPatch())?.number;
      AppFirebase.instance.setProp('app_patch', '${patch ?? 0}');
      var status = await _updater.checkForUpdate();
      if (status == UpdateStatus.outdated) {
        await _updater.update();
        status = await _updater.checkForUpdate();
      }
      ready = status == UpdateStatus.restartRequired;
      next = ready ? (await _updater.readNextPatch())?.number : null;
    } catch (e) {
      debugPrint('Shorebird: $e');
    } finally {
      checking = false;
      notifyListeners();
    }
    return ready;
  }

  /// Closes and opens Taskly again, so the new patch runs.
  Future<void> restart() async {
    AppFirebase.instance.log('update_restart', {'to_patch': next ?? 0});
    try {
      await _channel.invokeMethod<void>('restartApp');
    } catch (e) {
      debugPrint('Restart: $e');
      await SystemNavigator.pop();
    }
  }
}
