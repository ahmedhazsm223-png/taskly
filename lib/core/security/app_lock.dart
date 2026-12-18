import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';

/// App lock: a 4-digit PIN, and the fingerprint / face if the phone has it.
///
/// The PIN is never saved as it is: only a salted SHA-256 of it.
/// After 5 wrong tries the pad waits 30 seconds.
class AppLock extends ChangeNotifier {
  AppLock._();

  static final AppLock instance = AppLock._();

  static const pinLength = 4;
  static const _pinKey = 'lock_pin_hash';
  static const _saltKey = 'lock_pin_salt';
  static const _bioKey = 'lock_biometric';
  static const _maxTries = 5;
  static const cooldown = Duration(seconds: 30);

  /// Lock again when the app was away longer than this.
  static const relockAfter = Duration(seconds: 30);

  final _auth = LocalAuthentication();
  SharedPrefHelper get _cache => SharedPrefHelper.instance;

  int _wrong = 0;
  DateTime? _waitUntil;

  bool get enabled => _cache.getString(_pinKey) != null;
  bool get useBiometric => enabled && (_cache.getBool(_bioKey) ?? false);

  /// Seconds left before the pad works again (0 = works now).
  int get waitSeconds {
    final w = _waitUntil;
    if (w == null) return 0;
    final s = w.difference(DateTime.now()).inSeconds + 1;
    return s > 0 ? s : 0;
  }

  String _hash(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  Future<void> setPin(String pin) async {
    final r = Random.secure();
    final salt = base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
    await _cache.setString(_saltKey, salt);
    await _cache.setString(_pinKey, _hash(pin, salt));
    notifyListeners();
  }

  /// True when [pin] is right. Wrong tries count toward the 30 s wait.
  bool check(String pin) {
    if (waitSeconds > 0) return false;
    final salt = _cache.getString(_saltKey) ?? '';
    final ok = _hash(pin, salt) == _cache.getString(_pinKey);
    if (ok) {
      _wrong = 0;
      _waitUntil = null;
    } else if (++_wrong >= _maxTries) {
      _wrong = 0;
      _waitUntil = DateTime.now().add(cooldown);
    }
    return ok;
  }

  Future<void> setBiometric(bool on) async {
    await _cache.setBool(_bioKey, on);
    notifyListeners();
  }

  Future<void> turnOff() async {
    await _cache.remove(_pinKey);
    await _cache.remove(_saltKey);
    await _cache.remove(_bioKey);
    notifyListeners();
  }

  /// Does this phone have a fingerprint / face set up?
  Future<bool> canUseBiometric() async {
    if (kIsWeb) return false;
    try {
      if (!await _auth.isDeviceSupported()) return false;
      final list = await _auth.getAvailableBiometrics();
      return list.isNotEmpty;
    } on PlatformException {
      return false;
    }
  }

  /// A ringing alarm is on screen. It shows above the lock (no password to
  /// stop it or to open its app); Taskly locks again when it closes.
  bool get alarmOnTop => _alarm;
  bool _alarm = false;

  /// Closes the fingerprint prompt (an alarm's "open app" button just
  /// opened another app: the prompt must not cover it).
  /// For a few seconds the lock screen won't start the prompt by itself.
  void cancelPrompt() {
    _quietUntil = DateTime.now().add(const Duration(seconds: 4));
    _auth.stopAuthentication().ignore();
  }

  DateTime? _quietUntil;

  /// False right after an alarm opened another app.
  bool get mayAutoPrompt {
    final q = _quietUntil;
    return q == null || DateTime.now().isAfter(q);
  }

  void setAlarmOnTop(bool on) {
    if (_alarm == on) return;
    _alarm = on;
    if (on) _auth.stopAuthentication().ignore();
    notifyListeners();
  }

  /// Shows the phone's fingerprint prompt. True when it passed.
  Future<bool> askBiometric(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } on PlatformException {
      return false;
    }
  }
}
