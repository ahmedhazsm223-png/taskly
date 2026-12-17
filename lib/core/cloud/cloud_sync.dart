import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:to_do_task/core/backup/backup_service.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';

enum CloudStatus { off, saving, saved, waiting }

/// Why signing in did not work.
enum CloudSignInError { canceled, notSetUp, failed }

/// Cloud save: the user signs in with Google and a copy of their tasks is
/// kept in Firestore at users/{uid}. Every change is uploaded a few seconds
/// later. On a new phone, signing in brings the tasks back.
///
/// Photos, files and voice notes stay on the phone (only text is sent).
/// The Firestore rules let each person read and write only their own copy.
class CloudSync extends ChangeNotifier {
  CloudSync._();

  static final CloudSync instance = CloudSync._();

  static const _onKey = 'cloud_on';
  static const _lastKey = 'cloud_last';
  static const _hashKey = 'cloud_hash';

  /// Firestore keeps one document under 1 MB.
  static const _maxSize = 900000;

  AddTaskCubit? _cubit;
  StreamSubscription<Object?>? _sub;
  Timer? _debounce;
  bool _googleReady = false;
  CloudStatus _status = CloudStatus.off;

  SharedPrefHelper get _prefs => SharedPrefHelper.instance;

  bool get available => AppFirebase.instance.isReady;

  User? get user => available ? FirebaseAuth.instance.currentUser : null;

  /// True when the user chose "Phone + cloud" and is signed in.
  bool get isOn => user != null && (_prefs.getBool(_onKey) ?? false);

  CloudStatus get status => isOn ? _status : CloudStatus.off;

  DateTime? get lastSaved => DateTime.tryParse(_prefs.getString(_lastKey) ?? '');

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);

  void _set(CloudStatus s) {
    _status = s;
    notifyListeners();
  }

  /// Watches the task list and uploads after each change.
  void attach(AddTaskCubit cubit) {
    _sub?.cancel();
    _cubit = cubit;
    _sub = cubit.stream.listen((_) => _schedule());
    if (isOn) {
      _status = CloudStatus.saved;
      _schedule();
    }
  }

  void detach(AddTaskCubit cubit) {
    if (_cubit != cubit) return;
    _sub?.cancel();
    _debounce?.cancel();
    _cubit = null;
  }

  void _schedule() {
    if (!isOn) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 3), saveNow);
  }

  /// Uploads now (skipped when nothing changed). True when saved.
  Future<bool> saveNow({bool force = false}) async {
    final cubit = _cubit;
    final u = user;
    if (cubit == null || u == null || !isOn) return false;
    final json = jsonEncode(BackupService(cubit).cloudData());
    final hash = md5.convert(utf8.encode(json)).toString();
    if (!force && hash == _prefs.getString(_hashKey)) {
      if (_status != CloudStatus.saved) _set(CloudStatus.saved);
      return true;
    }
    if (json.length > _maxSize) {
      _set(CloudStatus.waiting);
      return false;
    }
    _set(CloudStatus.saving);
    try {
      await _doc(u.uid).set({
        'data': json,
        'app': AppFirebase.appVersion,
        'updatedAt': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 20));
      await _prefs.setString(_hashKey, hash);
      await _prefs.setString(_lastKey, DateTime.now().toIso8601String());
      _set(CloudStatus.saved);
      AppFirebase.instance.log('cloud_saved');
      return true;
    } catch (e) {
      // No internet: Firestore keeps the change and sends it later.
      debugPrint('Cloud save: $e');
      _set(CloudStatus.waiting);
      return false;
    }
  }

  /// Adds the tasks from the cloud that are not on this phone.
  /// Returns how many came back.
  Future<int> restore() async {
    final cubit = _cubit;
    final u = user;
    if (cubit == null || u == null) return 0;
    final snap = await _doc(u.uid).get().timeout(const Duration(seconds: 20));
    final raw = snap.data()?['data'];
    if (raw is! String) return 0;
    return BackupService(cubit)
        .restoreData(jsonDecode(raw) as Map<String, dynamic>);
  }

  /// Google sign-in, then the cloud copy is merged in and saved again.
  /// Returns how many tasks came back from the cloud.
  Future<({int restored, CloudSignInError? error})> signIn() async {
    if (!available) return (restored: 0, error: CloudSignInError.failed);
    try {
      final google = GoogleSignIn.instance;
      if (!_googleReady) {
        await google.initialize();
        _googleReady = true;
      }
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      await FirebaseAuth.instance
          .signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      await _prefs.setBool(_onKey, true);
      await _prefs.remove(_hashKey);
      _set(CloudStatus.saving);
      var restored = 0;
      try {
        restored = await restore();
      } catch (e) {
        debugPrint('Cloud restore: $e');
      }
      await saveNow(force: true);
      AppFirebase.instance.log('cloud_on');
      return (restored: restored, error: null);
    } on GoogleSignInException catch (e) {
      debugPrint('Google sign-in: ${e.code} ${e.description}');
      return (
        restored: 0,
        error: e.code == GoogleSignInExceptionCode.canceled
            ? CloudSignInError.canceled
            : e.code == GoogleSignInExceptionCode.clientConfigurationError ||
                    e.code == GoogleSignInExceptionCode.providerConfigurationError
                ? CloudSignInError.notSetUp
                : CloudSignInError.failed,
      );
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase sign-in: ${e.code}');
      return (
        restored: 0,
        error: e.code == 'operation-not-allowed'
            ? CloudSignInError.notSetUp
            : CloudSignInError.failed,
      );
    } catch (e) {
      debugPrint('Sign-in: $e');
      final notSetUp = '$e'.contains('serverClientId');
      return (
        restored: 0,
        error: notSetUp ? CloudSignInError.notSetUp : CloudSignInError.failed,
      );
    }
  }

  /// Back to "phone only". The copy in the cloud stays unless [deleteCopy].
  Future<void> turnOff({bool deleteCopy = false}) async {
    _debounce?.cancel();
    final u = user;
    if (deleteCopy && u != null) {
      try {
        await _doc(u.uid).delete().timeout(const Duration(seconds: 20));
      } catch (e) {
        debugPrint('Cloud delete: $e');
      }
    }
    await _prefs.setBool(_onKey, false);
    await _prefs.remove(_hashKey);
    await _prefs.remove(_lastKey);
    try {
      await FirebaseAuth.instance.signOut();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    _set(CloudStatus.off);
    AppFirebase.instance.log(deleteCopy ? 'cloud_deleted' : 'cloud_off');
  }
}
