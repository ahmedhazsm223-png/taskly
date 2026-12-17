import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:to_do_task/core/layout/responsive.dart';
import 'package:to_do_task/core/theme/app_colors.dart';

/// Opens a bottom sheet in the app's style: soft dark backdrop and a
/// smooth slide up.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool dismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isDismissible: dismissible,
    enableDrag: dismissible,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    constraints: const BoxConstraints(maxWidth: Responsive.maxContentWidth),
    sheetAnimationStyle: AnimationStyle(
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 260),
    ),
    builder: builder,
  );
}

/// The sheet's card: rounded top, grab handle, stays above the keyboard,
/// and scrolls when the screen is short.
///
/// [footer] (e.g. a Save button) stays pinned at the bottom, just above the
/// keyboard, while the rest scrolls.
class SheetSurface extends StatelessWidget {
  const SheetSurface({super.key, required this.child, this.footer});

  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          // A thin light line on top edge: looks like glass in dark mode.
          border: Border(
            top: BorderSide(
              color: dark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.04),
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.5 : 0.12),
              blurRadius: 30,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(child: _scroll(p)),
              if (footer != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 14),
                  child: footer,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scroll(AppPalette p) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(22, 10, 22, footer == null ? 22 : 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                child,
              ],
            ),
          );
}

/// Icon in a soft circle, big title, and a round close button.
class SheetHeader extends StatelessWidget {
  const SheetHeader({
    super.key,
    required this.title,
    required this.icon,
    this.subtitle,
  });

  final String title;
  final IconData icon;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        // Pops in when the sheet opens.
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.6, end: 1),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutBack,
          builder: (_, s, child) => Transform.scale(scale: s, child: child),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: p.chip, shape: BoxShape.circle),
            child: Icon(icon, size: 20, color: p.textPrimary),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: p.textPrimary,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: p.textSecondary),
                ),
            ],
          ),
        ),
        GestureDetector(
          onTap: () => Navigator.maybePop(context),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: p.chip, shape: BoxShape.circle),
            child: Icon(CupertinoIcons.xmark, size: 16, color: p.textSecondary),
          ),
        ),
      ],
    );
  }
}

/// A dialog button that looks native: iOS style on iPhone, Material on
/// Android.
Widget adaptiveAction(
  BuildContext context,
  String text,
  VoidCallback onPressed, {
  bool destructive = false,
}) {
  final ios = Theme.of(context).platform == TargetPlatform.iOS ||
      Theme.of(context).platform == TargetPlatform.macOS;
  if (ios) {
    return CupertinoDialogAction(
      onPressed: onPressed,
      isDestructiveAction: destructive,
      child: Text(text),
    );
  }
  return TextButton(
    onPressed: onPressed,
    style: destructive
        ? TextButton.styleFrom(foregroundColor: Colors.redAccent)
        : null,
    child: Text(text),
  );
}
