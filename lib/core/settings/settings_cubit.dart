import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:to_do_task/core/cache/cache_helper.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';

@immutable
class SettingsState {
  const SettingsState({
    required this.themeMode,
    required this.languageCode,
    this.userName = '',
    this.textScale = 1.0,
  });

  /// The user's text size in Taskly (× the phone's own size).
  final double textScale;

  /// system = follow the phone, light / dark = user override.
  final ThemeMode themeMode;
  final String languageCode;

  /// The name the user typed on first launch ('' = not asked yet).
  final String userName;
  bool get hasName => userName.isNotEmpty;

  Locale get locale => Locale(languageCode);
  bool get isArabic => languageCode == 'ar';

  SettingsState copyWith({
    ThemeMode? themeMode,
    String? languageCode,
    String? userName,
    double? textScale,
  }) =>
      SettingsState(
        themeMode: themeMode ?? this.themeMode,
        languageCode: languageCode ?? this.languageCode,
        userName: userName ?? this.userName,
        textScale: textScale ?? this.textScale,
      );
}

/// Theme mode + language, saved between app launches.
class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit({CacheHelper? cache})
      : _cache = cache ?? SharedPrefHelper.instance,
        super(const SettingsState(
          themeMode: ThemeMode.system,
          languageCode: 'en',
        )) {
    final savedTheme = _cache.getString(_themeKey);
    final savedLang = _cache.getString(_langKey);
    emit(SettingsState(
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == savedTheme,
        orElse: () => ThemeMode.system,
      ),
      languageCode: savedLang ?? _deviceLanguage(),
      userName: _cache.getString(_nameKey) ?? '',
      textScale: _cache.getDouble(_scaleKey) ?? 1.0,
    ));
  }

  static const _themeKey = 'theme_mode';
  static const _langKey = 'language';
  static const _nameKey = 'user_name';
  static const _scaleKey = 'text_scale';
  final CacheHelper _cache;

  static String _deviceLanguage() {
    final code = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return code == 'ar' ? 'ar' : 'en';
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    emit(state.copyWith(themeMode: mode));
    await _cache.setString(_themeKey, mode.name);
  }

  Future<void> setUserName(String name) async {
    final clean = name.trim();
    emit(state.copyWith(userName: clean));
    await _cache.setString(_nameKey, clean);
  }

  Future<void> setTextScale(double scale) async {
    emit(state.copyWith(textScale: scale));
    await _cache.setDouble(_scaleKey, scale);
  }

  Future<void> setLanguage(String code) async {
    emit(state.copyWith(languageCode: code));
    await _cache.setString(_langKey, code);
  }
}
