import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';

/// A category: 6 built-in ones (label from AppStrings by [id]) plus the
/// ones the user makes (label = [name]), saved on the phone.
class TaskCategory {
  const TaskCategory(this.id, this.icon, this.color, {this.name});

  final String id;
  final IconData icon;
  final Color color;

  /// Only for categories the user made.
  final String? name;

  bool get isCustom => name != null;

  /// 3D picture (Microsoft Fluent Emoji, MIT license: assets/emoji/LICENSE).
  String get image => isCustom
      ? 'assets/emoji/c${icons.indexOf(icon)}.png'
      : 'assets/emoji/$id.png';

  /// Picture for icon number [i] of [icons].
  static String imageOf(int i) => 'assets/emoji/c$i.png';

  static const List<TaskCategory> builtIn = [
    TaskCategory('work', CupertinoIcons.briefcase, Color(0xFF7FB8E8)),
    TaskCategory('home', CupertinoIcons.house, Color(0xFFF0B37E)),
    TaskCategory('study', CupertinoIcons.book, Color(0xFFB39DDB)),
    TaskCategory('personal', CupertinoIcons.person, Color(0xFF8CCB9B)),
    TaskCategory('shopping', CupertinoIcons.cart, Color(0xFFE9A1C8)),
    TaskCategory('health', CupertinoIcons.heart, Color(0xFFE88F8F)),
  ];

  /// Icons and colors the user can pick for a new category.
  /// (Stored by position, so the list order must not change.)
  static const List<IconData> icons = [
    CupertinoIcons.star,
    CupertinoIcons.flag,
    CupertinoIcons.car,
    CupertinoIcons.airplane,
    CupertinoIcons.gift,
    CupertinoIcons.music_note,
    CupertinoIcons.sportscourt,
    CupertinoIcons.paw,
    CupertinoIcons.money_dollar_circle,
    CupertinoIcons.game_controller,
    CupertinoIcons.tree,
    CupertinoIcons.chat_bubble_2,
  ];

  static const List<Color> colors = [
    Color(0xFF7FB8E8),
    Color(0xFFF0B37E),
    Color(0xFFB39DDB),
    Color(0xFF8CCB9B),
    Color(0xFFE9A1C8),
    Color(0xFFE88F8F),
    Color(0xFF7DCFC8),
    Color(0xFFE8CF7E),
  ];

  static const _key = 'custom_categories';
  static List<TaskCategory>? _custom;

  /// The user's own categories.
  static List<TaskCategory> get custom => _custom ??= _load();

  /// Built-in first, then the user's.
  static List<TaskCategory> get all => [...builtIn, ...custom];

  static TaskCategory? byId(String? id) {
    if (id == null) return null;
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Makes and saves a new category; returns it.
  static TaskCategory add(String name, int iconIndex, int colorIndex) {
    final c = TaskCategory(
      'c${DateTime.now().microsecondsSinceEpoch}',
      icons[iconIndex % icons.length],
      colors[colorIndex % colors.length],
      name: name.trim(),
    );
    _custom = [...custom, c];
    _save();
    return c;
  }

  static void remove(String id) {
    _custom = custom.where((c) => c.id != id).toList();
    _save();
  }

  /// Adds the categories of a backup that are not here yet.
  static void mergeJson(String raw) {
    final mine = custom.map((c) => c.id).toSet();
    final saved = _custom;
    try {
      SharedPrefHelper.instance.setString(_key, raw);
      _custom = null;
      final theirs = _load().where((c) => !mine.contains(c.id));
      _custom = [...?saved, ...theirs];
    } catch (_) {
      _custom = saved;
    }
    _save();
  }

  static List<TaskCategory> _load() {
    try {
      final raw = SharedPrefHelper.instance.getString(_key);
      if (raw == null) return [];
      return [
        for (final m in jsonDecode(raw) as List)
          TaskCategory(
            m['id'] as String,
            icons[(m['icon'] as int) % icons.length],
            colors[(m['color'] as int) % colors.length],
            name: m['name'] as String,
          ),
      ];
    } catch (_) {
      return []; // not set up yet (e.g. in tests) or bad data
    }
  }

  static void _save() {
    try {
      SharedPrefHelper.instance.setString(
        _key,
        jsonEncode([
          for (final c in custom)
            {
              'id': c.id,
              'name': c.name,
              'icon': icons.indexOf(c.icon),
              'color': colors.indexOf(c.color),
            },
        ]),
      );
    } catch (_) {}
  }
}
