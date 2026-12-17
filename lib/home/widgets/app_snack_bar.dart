import 'dart:async';

import 'package:flutter/material.dart';
import 'package:to_do_task/core/theme/app_colors.dart';

/// Pill-shaped message that slides up above the input bar.
/// Pass [actionLabel] + [onAction] for a button such as "Undo".
///
/// Drawn in the app's Overlay (like dialogs), so it always shows on top.
/// Only one message is shown at a time: a new one replaces the old one.
void showAppSnackBar(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  _AppToast.current?.remove();
  final overlay = Overlay.of(context, rootOverlay: true);
  final toast = _AppToast(
    message: message,
    actionLabel: actionLabel,
    onAction: onAction,
    duration: Duration(seconds: onAction != null ? 4 : 2),
  );
  _AppToast.current = toast;
  overlay.insert(toast.entry);
}

class _AppToast {
  _AppToast({
    required this.message,
    required this.duration,
    this.actionLabel,
    this.onAction,
  }) {
    entry =
        OverlayEntry(builder: (_) => _ToastView(toast: this, key: _viewKey));
  }

  static _AppToast? current;

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  late final OverlayEntry entry;
  final _viewKey = GlobalKey<_ToastViewState>();
  bool _removed = false;

  /// Removes at once (used when a newer message replaces this one).
  void remove() {
    if (_removed) return;
    _removed = true;
    if (current == this) current = null;
    entry.remove();
  }

  /// Animates out, then removes.
  Future<void> dismiss() async {
    await _viewKey.currentState?.hide();
    remove();
  }
}

class _ToastView extends StatefulWidget {
  const _ToastView({required this.toast, super.key});

  final _AppToast toast;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 200),
  )..forward();
  late final Animation<double> _curve = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutBack,
    reverseCurve: Curves.easeIn,
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.toast.duration, widget.toast.dismiss);
  }

  Future<void> hide() async {
    _timer?.cancel();
    if (mounted) await _c.reverse();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = widget.toast;
    final mq = MediaQuery.of(context);
    final hasAction = t.actionLabel != null;

    return Positioned(
      left: 20,
      right: 20,
      // Just above the "add task" bar (or the keyboard when it is open).
      bottom: mq.viewInsets.bottom + mq.padding.bottom + 96,
      child: AnimatedBuilder(
        animation: _curve,
        builder: (context, child) => Opacity(
          opacity: _c.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 30 * (1 - _curve.value)),
            child:
                Transform.scale(scale: 0.9 + 0.1 * _curve.value, child: child),
          ),
        ),
        child: Center(
          child: Material(
            color: p.primary,
            shape: const StadiumBorder(),
            elevation: 8,
            shadowColor: Colors.black54,
            child: Padding(
              padding: hasAction
                  ? const EdgeInsets.fromLTRB(22, 6, 6, 6)
                  : const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      t.message,
                      style: TextStyle(
                        color: p.onPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  if (hasAction) ...[
                    const SizedBox(width: 12),
                    TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: p.onPrimary.withValues(alpha: 0.15),
                        foregroundColor: p.onPrimary,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onPressed: () {
                        t.onAction?.call();
                        t.dismiss();
                      },
                      child: Text(
                        t.actionLabel!,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
