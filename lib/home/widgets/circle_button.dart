import 'package:flutter/material.dart';
import 'package:to_do_task/core/theme/app_colors.dart';

/// Round white (dark: gray) icon button with a soft shadow.
class CircleButton extends StatelessWidget {
  const CircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 44,
    this.flat = false,
    this.label,
  });

  /// Read by TalkBack and shown on long-press.
  final String? label;

  final IconData icon;
  final VoidCallback onTap;
  final double size;

  /// Flat = thin border instead of a shadow (used inside cards).
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: flat ? Colors.transparent : p.surface,
        shape: BoxShape.circle,
        border: flat ? Border.all(color: p.border) : null,
        boxShadow: flat ? null : p.shadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: label == null
              ? null
              : () => ScaffoldMessenger.maybeOf(context)
                ?..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(
                  content: Text(label!),
                  duration: const Duration(milliseconds: 900),
                )),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Icon(
              icon,
              semanticLabel: label,
              key: ValueKey(icon),
              size: size * 0.42,
              color: p.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
