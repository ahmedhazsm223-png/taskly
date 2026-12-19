import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/launcher/app_launcher.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';

/// Settings → Tools → App icon: five colors for the home-screen icon.
Future<void> showAppIconSheet(BuildContext context) {
  AppFirebase.instance.screen('app_icon');
  return showAppSheet<void>(context, builder: (_) => const _AppIconSheet());
}

/// Same colors as res/drawable/icon_bg_*.xml.
const _icons = <(String, List<Color>)>[
  ('classic', [Color(0xFF111111), Color(0xFF111111)]),
  ('ocean', [Color(0xFF0A84FF), Color(0xFF5AC8FA)]),
  ('violet', [Color(0xFF5E5CE6), Color(0xFFBF5AF2)]),
  ('sunset', [Color(0xFFFF375F), Color(0xFFFF9F0A)]),
  ('forest', [Color(0xFF1E8E3E), Color(0xFF30D158)]),
];

class _AppIconSheet extends StatefulWidget {
  const _AppIconSheet();

  @override
  State<_AppIconSheet> createState() => _AppIconSheetState();
}

class _AppIconSheetState extends State<_AppIconSheet> {
  String? _current;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    AppLauncher.instance.getIcon().then((v) {
      if (mounted) setState(() => _current = v);
    });
  }

  Future<void> _pick(String name) async {
    if (name == _current) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _current = name;
      _changed = true;
    });
    await AppLauncher.instance.setIcon(name);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    return SheetSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetHeader(
            title: tr.iconTitle,
            icon: CupertinoIcons.app_badge,
            subtitle: tr.iconSubtitle,
          ),
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 18,
            runSpacing: 18,
            children: [
              for (final (i, (name, colors)) in _icons.indexed)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: Duration(milliseconds: 350 + i * 80),
                  curve: Curves.easeOutBack,
                  builder: (_, v, c) => Transform.scale(scale: v, child: c),
                  child: _IconChoice(
                    colors: colors,
                    label: tr.iconName(name),
                    selected: _current == name,
                    onTap: () => _pick(name),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Text(
              _changed ? tr.iconChanged : tr.iconNote,
              key: ValueKey(_changed),
              style: TextStyle(
                color: _changed ? const Color(0xFF30D158) : p.textHint,
                fontSize: 12.5,
                fontWeight: _changed ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice({
    required this.colors,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final List<Color> colors;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: selected ? p.primary : Colors.transparent,
                  width: 2.5,
                ),
              ),
              child: AnimatedScale(
                scale: selected ? 1 : 0.92,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutBack,
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      colors: colors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08)),
                    boxShadow: [
                      BoxShadow(
                        color: colors.last.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(CupertinoIcons.checkmark_alt_circle,
                      color: Colors.white, size: 32),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? p.textPrimary : p.textSecondary,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
