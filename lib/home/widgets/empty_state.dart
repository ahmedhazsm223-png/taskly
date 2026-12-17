import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:to_do_task/core/theme/app_colors.dart';

/// Floating illustration (stacked task cards + check badge) with a title.
/// Drawn with widgets, so it follows light / dark mode automatically.
class EmptyState extends StatefulWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.body,
    this.compact = false,
    this.emoji,
  });

  final String title;
  final String body;

  /// A 3D emoji from assets/emoji (e.g. 'e_seed') instead of the cards.
  final String? emoji;

  /// Smaller version used inside the list (no results for a filter).
  final bool compact;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat(reverse: true, count: 4); // floats a little, then rests

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final scale = widget.compact ? 0.7 : 1.0;

    return TweenAnimationBuilder<double>(
      // Fade + rise in when it first appears.
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child:
            Transform.translate(offset: Offset(0, 20 * (1 - t)), child: child),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _float,
            builder: (_, __) {
              final v = Curves.easeInOut.transform(_float.value);
              return SizedBox(
                width: 240 * scale,
                height: 220 * scale,
                child: Transform.scale(
                  scale: scale,
                  child: widget.emoji == null
                      ? _Illustration(p: p, float: v)
                      : _EmojiArt(p: p, float: v, emoji: widget.emoji!),
                ),
              );
            },
          ),
          SizedBox(height: 24 * scale),
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: widget.compact ? 18 : 24,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          if (widget.body.isNotEmpty) const SizedBox(height: 8),
          if (widget.body.isNotEmpty)
          Text(
            widget.body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              color: p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({required this.p, required this.float});

  final AppPalette p;

  /// 0..1, drives the gentle up/down motion.
  final double float;

  @override
  Widget build(BuildContext context) {
    final dy = (float - 0.5) * 10;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        // Soft glow behind everything.
        Container(
          width: 200,
          height: 200,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.surface.withValues(alpha: 0.6),
          ),
        ),
        // Back card.
        Transform.translate(
          offset: Offset(-26, -8 - dy * 0.4),
          child: Transform.rotate(
            angle: -10 * pi / 180,
            child: _card(width: 120, height: 140, color: p.highlight),
          ),
        ),
        // Middle card.
        Transform.translate(
          offset: Offset(28, -2 + dy * 0.5),
          child: Transform.rotate(
            angle: 8 * pi / 180,
            child: _card(width: 120, height: 140, color: p.chip),
          ),
        ),
        // Front card with checklist rows.
        Transform.translate(
          offset: Offset(0, 8 + dy),
          child: Container(
            width: 140,
            height: 158,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(22),
              boxShadow: p.shadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _row(done: true, width: 70),
                const SizedBox(height: 16),
                _row(done: true, width: 52),
                const SizedBox(height: 16),
                _row(done: true, width: 62),
              ],
            ),
          ),
        ),
        // Big check badge.
        Transform.translate(
          offset: Offset(66, -58 + dy * 1.4),
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: p.primary,
              shape: BoxShape.circle,
              boxShadow: p.shadow,
            ),
            child: Icon(Icons.check_rounded, color: p.onPrimary, size: 30),
          ),
        ),
        // Little sparkles.
        _dot(const Offset(-92, -62), 10, dy * -0.8),
        _dot(const Offset(-78, 70), 7, dy * 0.6),
        _dot(const Offset(96, 54), 8, dy * -0.5),
        Transform.translate(
          offset: Offset(-60, -88 + dy * 0.7),
          child: Icon(CupertinoIcons.sparkles, size: 22, color: p.textHint),
        ),
      ],
    );
  }

  Widget _card({
    required double width,
    required double height,
    required Color color,
  }) =>
      Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
        ),
      );

  Widget _row({required bool done, required double width}) => Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? p.primary : Colors.transparent,
              border: Border.all(color: p.primary, width: 1.6),
            ),
            child: done
                ? Icon(Icons.check_rounded, size: 12, color: p.onPrimary)
                : null,
          ),
          const SizedBox(width: 10),
          Container(
            width: width,
            height: 8,
            decoration: BoxDecoration(
              color: p.chip,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      );

  Widget _dot(Offset at, double size, double shift) => Transform.translate(
        offset: at.translate(0, shift),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.textHint.withValues(alpha: 0.6),
          ),
        ),
      );
}

/// A big 3D emoji floating on a soft glow, with little sparkles.
class _EmojiArt extends StatelessWidget {
  const _EmojiArt({required this.p, required this.float, required this.emoji});

  final AppPalette p;
  final double float;
  final String emoji;

  @override
  Widget build(BuildContext context) {
    final dy = (float - 0.5) * 12;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Container(
          width: 190,
          height: 190,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              p.primary.withValues(alpha: 0.14),
              p.surface.withValues(alpha: 0.0),
            ]),
          ),
        ),
        Container(
          width: 150,
          height: 150,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.surface.withValues(alpha: 0.7),
          ),
        ),
        // Shadow that grows when the emoji goes down.
        Transform.translate(
          offset: const Offset(0, 74),
          child: Container(
            width: 70 + dy * 1.5,
            height: 10,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: Colors.black.withValues(alpha: 0.10 + dy * 0.004),
            ),
          ),
        ),
        Transform.translate(
          offset: Offset(0, -6 + dy),
          child: Transform.rotate(
            angle: (float - 0.5) * 0.12,
            child: Image.asset('assets/emoji/$emoji.png',
                width: 120, height: 120),
          ),
        ),
        Transform.translate(
          offset: Offset(-82, -60 + dy * -0.7),
          child: Icon(CupertinoIcons.sparkles, size: 22, color: p.textHint),
        ),
        _spark(const Offset(84, -48), 9, dy * 0.6),
        _spark(const Offset(-74, 52), 7, dy * -0.5),
        _spark(const Offset(78, 60), 6, dy * 0.8),
      ],
    );
  }

  Widget _spark(Offset at, double size, double shift) => Transform.translate(
        offset: at.translate(0, shift),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.primary.withValues(alpha: 0.35),
          ),
        ),
      );
}
