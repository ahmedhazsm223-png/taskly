import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/home/models/task_model.dart';

/// An app on the phone's home screen.
@immutable
class PhoneApp {
  const PhoneApp({required this.name, required this.package, this.icon});

  final String name;
  final String package;

  /// PNG bytes of the app's icon.
  final Uint8List? icon;
}

/// Opens other apps, the dialer, WhatsApp and links
/// (Android side: MainActivity.kt, channel "taskly/launcher").
class AppLauncher {
  AppLauncher._();

  static final AppLauncher instance = AppLauncher._();

  static const MethodChannel _channel = MethodChannel('taskly/launcher');

  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<List<PhoneApp>>? _apps;

  /// Apps on the home screen, A to Z. Loaded once, then kept.
  Future<List<PhoneApp>> apps() => _apps ??= _loadApps();

  Future<List<PhoneApp>> _loadApps() async {
    if (!supported) return const [];
    try {
      final raw = await _channel.invokeListMethod<Map>('apps') ?? const [];
      return [
        for (final m in raw)
          PhoneApp(
            name: m['name'] as String? ?? '',
            package: m['package'] as String? ?? '',
            icon: m['icon'] as Uint8List?,
          ),
      ];
    } catch (e) {
      debugPrint('Apps list: $e');
      _apps = null; // try again next time
      return const [];
    }
  }

  /// The icon of an installed app, or null.
  Future<Uint8List?> iconOf(String package) async {
    for (final a in await apps()) {
      if (a.package == package) return a.icon;
    }
    return null;
  }

  /// Runs a task's action. Returns false if it could not be opened.
  /// Opens the phone's calendar app with a new event filled in.
  /// No date → an all-day event today.
  /// Calling codes for "0…" numbers, by SIM country.
  static const _callingCodes = {
    'eg': '20', 'sa': '966', 'ae': '971', 'kw': '965', 'qa': '974',
    'bh': '973', 'om': '968', 'jo': '962', 'lb': '961', 'iq': '964',
    'sy': '963', 'ye': '967', 'ps': '970', 'ma': '212', 'dz': '213',
    'tn': '216', 'ly': '218', 'sd': '249', 'tr': '90', 'us': '1',
    'ca': '1', 'gb': '44', 'de': '49', 'fr': '33', 'it': '39',
  };

  /// Sets [TaskAction.countryCode] from the SIM card (Egypt if unknown).
  Future<void> loadCountryCode() async {
    if (!supported) return;
    try {
      final iso = await _channel.invokeMethod<String>('simCountry');
      final code = _callingCodes[iso];
      if (code != null) TaskAction.countryCode = code;
    } on PlatformException {
      // keep the default
    }
  }

  /// Opens the phone's contacts to pick one number. Null = cancelled.
  Future<({String name, String number})?> pickContact() async {
    if (!supported) return null;
    try {
      final m = await _channel.invokeMapMethod<String, String>('pickContact');
      if (m == null || (m['number'] ?? '').isEmpty) return null;
      return (name: m['name'] ?? '', number: m['number']!);
    } on PlatformException {
      return null;
    }
  }

  /// App icon on the home screen: classic, ocean, violet, sunset, forest.
  Future<String> getIcon() async {
    if (!supported) return 'classic';
    try {
      return await _channel.invokeMethod<String>('getIcon') ?? 'classic';
    } on PlatformException {
      return 'classic';
    }
  }

  Future<void> setIcon(String name) async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<bool>('setIcon', {'name': name});
    } on PlatformException catch (e) {
      debugPrint('setIcon failed: $e');
    }
  }

  Future<bool> addToCalendar({
    required String title,
    String notes = '',
    DateTime? at,
  }) async {
    final now = DateTime.now();
    final start = at ?? DateTime(now.year, now.month, now.day);
    try {
      return await _channel.invokeMethod<bool>('addToCalendar', {
            'title': title,
            'notes': notes,
            'begin': start.millisecondsSinceEpoch,
            'allDay': at == null,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> run(TaskAction action) async {
    if (!supported) return false;
    try {
      final ok = action.kind == TaskActionKind.app
          ? await _channel.invokeMethod<bool>(
              'openApp', {'package': action.value})
          : await _channel.invokeMethod<bool>('openUri', {'uri': action.uri});
      return ok ?? false;
    } catch (e) {
      debugPrint('Open action: $e');
      return false;
    }
  }

  /// Opens a web link (e.g. the store page for an update).
  Future<bool> openLink(String url) async {
    try {
      return await _channel.invokeMethod<bool>('openUri', {'uri': url}) ??
          false;
    } catch (e) {
      debugPrint('Open link: $e');
      return false;
    }
  }
}
