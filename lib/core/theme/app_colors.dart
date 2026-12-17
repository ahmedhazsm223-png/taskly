import 'package:flutter/material.dart';

/// Colors for one theme (light or dark). Read it with `context.palette`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.primary,
    required this.onPrimary,
    required this.textPrimary,
    required this.textSecondary,
    required this.textHint,
    required this.border,
    required this.chip,
    required this.highlight,
    required this.danger,
    required this.shadow,
  });

  final Color background;
  final Color surface;

  /// Main button color (black in light mode, white in dark mode).
  final Color primary;
  final Color onPrimary;
  final Color textPrimary;
  final Color textSecondary;
  final Color textHint;
  final Color border;
  final Color chip;
  final Color highlight;

  /// Overdue tasks.
  final Color danger;
  final List<BoxShadow> shadow;

  static const AppPalette light = AppPalette(
    background: Color(0xFFEFEFEF),
    surface: Colors.white,
    primary: Color(0xFF111111),
    onPrimary: Colors.white,
    textPrimary: Color(0xFF111111),
    textSecondary: Color(0xFFA6A6A6),
    textHint: Color(0xFFC2C2C2),
    border: Color(0xFFE4E4E4),
    chip: Color(0xFFE6E6E6),
    highlight: Color(0xFFCFE6F8),
    danger: Color(0xFFD9534F),
    shadow: [
      BoxShadow(color: Color(0x14000000), blurRadius: 24, offset: Offset(0, 8)),
    ],
  );

  static const AppPalette dark = AppPalette(
    background: Color(0xFF0E0E0F),
    surface: Color(0xFF1C1C1E),
    primary: Color(0xFFF2F2F2),
    onPrimary: Color(0xFF111111),
    textPrimary: Color(0xFFF2F2F2),
    textSecondary: Color(0xFF8A8A8E),
    textHint: Color(0xFF5C5C60),
    border: Color(0xFF2C2C2E),
    chip: Color(0xFF2C2C2E),
    highlight: Color(0xFF1E3A52),
    danger: Color(0xFFFF7B72),
    shadow: [
      BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8)),
    ],
  );

  /// Accent colors a task can be tagged with.
  /// Index 0 means "default" and is drawn with [primary] (black / white).
  static const List<Color> taskAccents = [
    Color(0xFF111111),
    Color(0xFF7FB8E8),
    Color(0xFFE88F8F),
    Color(0xFF8CCB9B),
    Color(0xFFF0B37E),
    Color(0xFFE9A1C8),
    Color(0xFF7FCFC8),
    Color(0xFFEBD27A),
  ];

  Color accent(int index) => index == 0 ? primary : taskAccents[index];

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      background: l(background, other.background),
      surface: l(surface, other.surface),
      primary: l(primary, other.primary),
      onPrimary: l(onPrimary, other.onPrimary),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textHint: l(textHint, other.textHint),
      border: l(border, other.border),
      chip: l(chip, other.chip),
      highlight: l(highlight, other.highlight),
      danger: l(danger, other.danger),
      shadow: BoxShadow.lerpList(shadow, other.shadow, t)!,
    );
  }
}

extension AppPaletteX on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}
