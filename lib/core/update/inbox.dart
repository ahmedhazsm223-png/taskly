import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';

/// One message you sent from Remote Config (announcement_en / _ar).
class InboxMessage {
  InboxMessage({
    required this.id,
    required this.en,
    required this.ar,
    required this.at,
    this.readAt,
  });

  final String id;
  final String en;
  final String ar;
  final DateTime at;
  DateTime? readAt;

  bool get isRead => readAt != null;

  String text(bool arabic) => arabic ? (ar.isEmpty ? en : ar) : (en.isEmpty ? ar : en);

  Map<String, dynamic> toJson() => {
        'id': id,
        'en': en,
        'ar': ar,
        'at': at.toIso8601String(),
        if (readAt != null) 'readAt': readAt!.toIso8601String(),
      };

  static InboxMessage? fromJson(Object? j) {
    if (j is! Map) return null;
    final at = DateTime.tryParse('${j['at']}');
    if (at == null) return null;
    return InboxMessage(
      id: '${j['id']}',
      en: '${j['en'] ?? ''}',
      ar: '${j['ar'] ?? ''}',
      at: at,
      readAt: DateTime.tryParse('${j['readAt'] ?? ''}'),
    );
  }
}

/// The messages behind the bell. Each new text you publish becomes a new
/// unread message (red dot). Once read, it is removed after one day.
class Inbox extends ChangeNotifier {
  Inbox._() {
    _load();
  }

  static final Inbox instance = Inbox._();

  static const _key = 'inbox_v1';
  static const _seenKey = 'inbox_ids_v1';
  static const keepAfterRead = Duration(days: 1);

  final List<InboxMessage> _items = [];
  final Set<String> _seen = {};

  SharedPrefHelper get _prefs => SharedPrefHelper.instance;

  /// Newest first, without the ones read more than a day ago.
  List<InboxMessage> get items {
    _prune();
    return List.unmodifiable(_items);
  }

  int get unread => _items.where((m) => !m.isRead).length;

  void _load() {
    try {
      final list = jsonDecode(_prefs.getString(_key) ?? '[]') as List;
      _items
        ..clear()
        ..addAll(list.map(InboxMessage.fromJson).whereType<InboxMessage>());
      _seen.addAll(_prefs.getStringList(_seenKey) ?? const []);
    } catch (e) {
      debugPrint('Inbox: $e');
    }
    _prune();
  }

  Future<void> _save() async {
    await _prefs.setString(
        _key, jsonEncode([for (final m in _items) m.toJson()]));
    // Remember every message ever received, so a removed one never comes
    // back while the same text is still published.
    await _prefs.setStringList(_seenKey, _seen.toList());
  }

  void _prune() {
    final now = DateTime.now();
    final before = _items.length;
    _items.removeWhere(
        (m) => m.readAt != null && now.difference(m.readAt!) > keepAfterRead);
    if (_items.length != before) _save();
  }

  /// Id of the phone notification that shows a new message (it also puts
  /// the dot on Taskly's app icon).
  static const notificationId = 777001;

  /// Called for each new message (the home screen shows a notification).
  void Function(InboxMessage message)? onNew;

  /// A message from Remote Config. New text → new unread message.
  void receive(String en, String ar) {
    if (en.isEmpty && ar.isEmpty) return;
    final id = md5.convert(utf8.encode('$en|$ar')).toString();
    if (_seen.contains(id)) return;
    _seen.add(id);
    final message = InboxMessage(id: id, en: en, ar: ar, at: DateTime.now());
    _items.insert(0, message);
    _save();
    notifyListeners();
    onNew?.call(message);
  }

  /// Marks one message (or all, when [id] is null) as read.
  Future<void> markRead([String? id]) async {
    final now = DateTime.now();
    var changed = false;
    for (final m in _items) {
      if (!m.isRead && (id == null || m.id == id)) {
        m.readAt = now;
        changed = true;
      }
    }
    if (!changed) return;
    await _save();
    notifyListeners();
  }

  Future<void> remove(String id) async {
    _items.removeWhere((m) => m.id == id);
    await _save();
    notifyListeners();
  }
}
