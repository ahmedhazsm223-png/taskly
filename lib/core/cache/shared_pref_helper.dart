import 'package:shared_preferences/shared_preferences.dart';

import 'cache_helper.dart';

class SharedPrefHelper implements CacheHelper {
  SharedPrefHelper._();

  static final SharedPrefHelper instance = SharedPrefHelper._();

  late SharedPreferences _prefs;

  static Future<void> init() async {
    instance._prefs = await SharedPreferences.getInstance();
  }

  /// Reads the saved values again from the phone. Needed after another
  /// part of the app (e.g. the home screen widget, which runs separately)
  /// saved something.
  static Future<void> reload() => instance._prefs.reload();

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<bool> setString(String key, String value) =>
      _prefs.setString(key, value);

  @override
  int? getInt(String key) => _prefs.getInt(key);

  @override
  Future<bool> setInt(String key, int value) => _prefs.setInt(key, value);

  @override
  bool? getBool(String key) => _prefs.getBool(key);

  @override
  Future<bool> setBool(String key, bool value) => _prefs.setBool(key, value);

  @override
  double? getDouble(String key) => _prefs.getDouble(key);

  @override
  Future<bool> setDouble(String key, double value) =>
      _prefs.setDouble(key, value);

  @override
  List<String>? getStringList(String key) => _prefs.getStringList(key);

  @override
  Future<bool> setStringList(String key, List<String> value) =>
      _prefs.setStringList(key, value);

  @override
  bool containsKey(String key) => _prefs.containsKey(key);

  @override
  Future<bool> remove(String key) => _prefs.remove(key);

  @override
  Future<bool> clear() => _prefs.clear();
}
