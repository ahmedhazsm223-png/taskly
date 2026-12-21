import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:to_do_task/home/widgets/update_sheet.dart';
import 'package:to_do_task/core/holidays/holidays.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/layout/responsive.dart';
import 'package:to_do_task/core/theme/app_colors.dart';

import 'circle_button.dart';

/// Top of the home screen as a SliverAppBar: the round buttons stay pinned
/// at the top; the greeting and the big "Plan More. Forget Nothing."
/// shrink and fade away as you scroll, and a small "Taskly" title fades in.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.streak,
    required this.searching,
    required this.onSearch,
    required this.onCalendar,
    required this.onSettings,
    this.name = '',
  });

  /// The user's name for "Good morning, Sara 👋" ('' = no greeting).
  final String name;

  final int streak;
  final bool searching;
  final VoidCallback onSearch;
  final VoidCallback onCalendar;
  final VoidCallback onSettings;

  static const double _bar = 68;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        // Ramadan, Eid, New Year: the header dresses up.
        listenable: Holidays.instance,
        builder: (context, _) =>
            _build(context, Holidays.instance.seasonOn(DateTime.now())),
      );

  Widget _build(BuildContext context, Season? season) {
    final p = context.palette;
    final tr = context.tr;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final short = Responsive.isShort(context);
    final greet = name.isNotEmpty || season != null;
    // Room for the greeting and the two-line heading.
    final big =
        short ? 0.0 : 18 + (greet ? 6 + 24 * scale : 0) + 72 * scale + 10;

    TextStyle soft() =>
        TextStyle(color: p.textSecondary, fontWeight: FontWeight.w300);
    TextStyle bold() =>
        TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600);

    // 4 round buttons (Statistics is in Settings → Tools).
    const size = 42.0;
    const gap = SizedBox(width: 10);
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const NewsBell(size: size),
        gap,
        CircleButton(
          size: size,
          icon: searching ? CupertinoIcons.xmark : CupertinoIcons.search,
          label: searching
              ? MaterialLocalizations.of(context).closeButtonLabel
              : MaterialLocalizations.of(context).searchFieldLabel,
          onTap: onSearch,
        ),
        gap,
        CircleButton(
            size: size,
            icon: CupertinoIcons.calendar,
            label: tr.calendar,
            onTap: onCalendar),
        gap,
        Stack(
          clipBehavior: Clip.none,
          children: [
            CircleButton(
                size: size,
                icon: CupertinoIcons.gear,
                label: tr.settings,
                onTap: onSettings),
            // A new update is waiting: red dot on the gear.
            const PositionedDirectional(
                top: 0, end: 0, child: UpdateDot(size: 12)),
          ],
        ),
      ],
    );

    return SliverAppBar(
      pinned: true,
      automaticallyImplyLeading: false,
      toolbarHeight: _bar,
      collapsedHeight: _bar,
      expandedHeight: _bar + big,
      backgroundColor: p.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      flexibleSpace: LayoutBuilder(
        builder: (context, box) {
          // 1 = fully open, 0 = collapsed.
          final t =
              big == 0 ? 0.0 : ((box.maxHeight - _bar) / big).clamp(0.0, 1.0);
          final heading = Curves.easeOut.transform(t);
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // A soft line under the bar once the heading is gone.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Opacity(
                  opacity: (1 - t * 4).clamp(0.0, 1.0),
                  child: Container(height: 0.6, color: p.border),
                ),
              ),
              // Small title when collapsed.
              PositionedDirectional(
                start: 24,
                top: 0,
                height: _bar,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Opacity(
                    opacity: (1 - t * 2.5).clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, 8 * t),
                      child: Text(
                        season == null ? 'Taskly' : 'Taskly ${season.emoji}',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // The round buttons, always at the top.
              PositionedDirectional(
                end: 20,
                top: 14,
                child: buttons,
              ),
              // Ramadan lanterns, Eid balloons…: hanging next to the heading.
              if (big > 0 && season != null)
                PositionedDirectional(
                  end: 26,
                  top: _bar + 6 + (greet ? 30 * scale : 0) - (1 - heading) * 24,
                  child: Opacity(
                    opacity: heading,
                    child: _Garland(items: season.garland),
                  ),
                ),
              // New Year: Santa's sleigh flies across, now and then.
              if (big > 0 && season == Season.newYear)
                Positioned(
                  left: 0,
                  right: 0,
                  top: _bar - 30,
                  height: 40,
                  child: IgnorePointer(
                    child: Opacity(opacity: heading, child: const _SantaRide()),
                  ),
                ),
              // Greeting + big heading: shrink, fade and slide up.
              if (big > 0)
                PositionedDirectional(
                  start: 24,
                  end: 20,
                  top: _bar + 18 - (1 - heading) * 24,
                  child: Opacity(
                    opacity: heading,
                    child: Transform.scale(
                      scale: 0.9 + 0.1 * heading,
                      alignment: AlignmentDirectional.topStart,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (season != null) ...[
                            _SeasonTitle(
                              key: ValueKey(season),
                              season: season,
                              title: tr.seasonTitle(season),
                              who: tr.seasonWho(name),
                            ),
                            const SizedBox(height: 6),
                          ] else if (name.isNotEmpty) ...[
                            _Greeting(text: tr.greeting(name)),
                            const SizedBox(height: 6),
                          ],
                          Text.rich(
                            TextSpan(
                              style: const TextStyle(
                                fontSize: 30,
                                height: 1.15,
                                letterSpacing: -0.5,
                              ),
                              children: [
                                TextSpan(text: tr.planA, style: soft()),
                                TextSpan(text: tr.planB, style: bold()),
                                TextSpan(text: tr.forgetA, style: soft()),
                                TextSpan(text: tr.forgetB, style: bold()),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// "Good morning, Sara" + a hand that waves when the screen opens.
class _Greeting extends StatelessWidget {
  const _Greeting({required this.text});

  final String text;
  static const emoji = '👋';
  static const sparkles = <String>[];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: sparkles.isEmpty ? 1400 : 2200),
      builder: (context, t, _) {
        // Slide in during the first part, wave 3 times after.
        final enter = Curves.easeOutCubic.transform((t * 2.5).clamp(0, 1));
        final wave = t < 0.3
            ? 0.0
            : math.sin((t - 0.3) / 0.7 * math.pi * 6) * 0.35 * (1 - t);
        return Opacity(
          opacity: enter,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - enter)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: p.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Transform.rotate(
                  angle: wave,
                  alignment: Alignment.bottomRight,
                  child: const Text(emoji, style: TextStyle(fontSize: 18)),
                ),
                for (var i = 0; i < sparkles.length; i++)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 4),
                    child: Opacity(
                      opacity: ((t - 0.25 - i * 0.12) * 4).clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, math.sin(t * math.pi * 4 + i) * 3),
                        child: Text(sparkles[i],
                            style: const TextStyle(fontSize: 14)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Three decorations on strings of different lengths, swinging gently.
class _Garland extends StatefulWidget {
  const _Garland({required this.items});

  final List<String> items;

  @override
  State<_Garland> createState() => _GarlandState();
}

class _GarlandState extends State<_Garland>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  )..repeat();

  static const _strings = [14.0, 34.0, 22.0];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final line = context.palette.textHint.withValues(alpha: 0.5);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < widget.items.length; i++)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 10),
              child: Transform.rotate(
                angle: math.sin((_c.value + i * 0.3) * 2 * math.pi) * 0.12,
                alignment: Alignment.topCenter,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                        width: 1.2,
                        height: _strings[i % _strings.length],
                        color: line),
                    Text(widget.items[i],
                        style: TextStyle(fontSize: i == 1 ? 26 : 22)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Santa in his sleigh, pulled by two reindeer on reins, flying across the
/// sky in a soft wave with a trail of stars; then a pause, and again.
class _SantaRide extends StatefulWidget {
  const _SantaRide();

  @override
  State<_SantaRide> createState() => _SantaRideState();
}

class _SantaRideState extends State<_SantaRide>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  )..repeat();

  static const _w = 190.0; // width of the whole team

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(
      builder: (_, box) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          // Flies during the first 65% of the loop, then rests.
          final raw = (_c.value / 0.6).clamp(0.0, 1.0);
          if (raw <= 0 || raw >= 1) return const SizedBox.shrink();
          // Starts slowly, glides, slows down at the end.
          final t = Curves.easeInOutSine.transform(raw);
          final run = _c.value * 40; // soft running and bobbing
          // Fades in and out at the edges.
          final fade = math.min(1.0, math.min(raw, 1 - raw) * 10);
          // Right to left (reindeer first); left to right in Arabic.
          const seen = _w * 0.62; // width on screen after scaling
          final travel = box.maxWidth + seen + 20;
          final x = box.maxWidth + 10 - travel * t;
          // A gentle arc: rises in the middle of the sky, then comes down.
          final wave =
              -math.sin(t * math.pi) * 5 + math.sin(t * math.pi * 3) * 1.5;
          final team = SizedBox(
            width: _w,
            height: 60,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Reins from the sleigh to the reindeer.
                Positioned.fill(
                  child: CustomPaint(painter: _ReinsPainter(run)),
                ),
                // Two reindeer, legs bobbing out of step.
                for (var i = 0; i < 2; i++)
                  Positioned(
                    left: i * 38.0,
                    top: 14 + math.sin(run + i * 1.6) * 2,
                    child: Transform.rotate(
                      angle: math.sin(run + i * 1.6) * 0.05,
                      child: const Text('🦌', style: TextStyle(fontSize: 30)),
                    ),
                  ),
                // The sleigh with Santa and his bag of gifts.
                Positioned(
                  left: 96,
                  top: 6 + math.sin(run * 0.5) * 1.5,
                  child: const SizedBox(
                    width: 90,
                    height: 54,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 40,
                          top: 0,
                          child: Text('🎁', style: TextStyle(fontSize: 20)),
                        ),
                        Positioned(
                          left: 14,
                          top: 0,
                          child: Text('🎅', style: TextStyle(fontSize: 28)),
                        ),
                        Positioned(
                          left: 4,
                          top: 18,
                          child: Text('🛷', style: TextStyle(fontSize: 36)),
                        ),
                      ],
                    ),
                  ),
                ),
                // Trail of stars behind the sleigh.
                for (var i = 0; i < 4; i++)
                  Positioned(
                    left: 186 + i * 16.0,
                    top: 28 - math.sin(run * 0.7 + i) * 2,
                    child: Opacity(
                      // Each star twinkles softly.
                      opacity: ((0.9 - i * 0.2) *
                              (0.6 + 0.4 * math.sin(run * 0.8 + i * 1.3)))
                          .clamp(0.0, 1.0),
                      child:
                          Text('✨', style: TextStyle(fontSize: 14.0 - i * 2)),
                    ),
                  ),
              ],
            ),
          );
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: rtl ? box.maxWidth - x - seen : x,
                top: wave,
                child: Opacity(
                  opacity: fade,
                  child: Transform.rotate(
                    // Nose up while rising, down while coming down.
                    angle: math.cos(t * math.pi) * 0.05 * (rtl ? -1 : 1),
                    child: Transform.flip(
                      flipX: rtl,
                      child: Transform.scale(
                        scale: 0.62,
                        alignment: Alignment.topLeft,
                        child: team,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Thin golden reins from the sleigh to each reindeer.
class _ReinsPainter extends CustomPainter {
  _ReinsPainter(this.run);
  final double run;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFE8B84A)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    const sleigh = Offset(112, 36);
    for (var i = 0; i < 2; i++) {
      final deer = Offset(i * 38.0 + 22, 34 + math.sin(run + i * 1.6) * 3);
      final mid = Offset((deer.dx + sleigh.dx) / 2, sleigh.dy + 6);
      canvas.drawPath(
        Path()
          ..moveTo(sleigh.dx, sleigh.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, deer.dx, deer.dy),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ReinsPainter old) => old.run != run;
}

/// The event name, big and bold in the season's colors, with a light that
/// sweeps across it every few seconds; then ", Ahmed" and the emoji.
class _SeasonTitle extends StatefulWidget {
  const _SeasonTitle({
    super.key,
    required this.season,
    required this.title,
    required this.who,
  });

  final Season season;
  final String title;
  final String who;

  @override
  State<_SeasonTitle> createState() => _SeasonTitleState();
}

class _SeasonTitleState extends State<_SeasonTitle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = widget.season;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final glow = s.ink(dark: dark);
    // Dark mode: bright color with a white light. Light mode: deep color
    // with a soft light, so it stays readable on white.
    final deep = dark
        ? Color.lerp(s.gradient.last, glow, 0.35)!
        : Color.lerp(glow, Colors.black, 0.25)!;
    final shine = dark ? Colors.white : Color.lerp(glow, Colors.white, 0.55)!;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutBack,
      builder: (_, enter, child) => Opacity(
        opacity: enter.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: 0.85 + 0.15 * enter,
          alignment: AlignmentDirectional.centerStart,
          child: child,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (_, child) {
              // The light runs during the first half, then rests.
              final x = (_c.value * 2).clamp(0.0, 1.0) * 3 - 1;
              return ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (r) => LinearGradient(
                  begin: Alignment(x - 1, 0),
                  end: Alignment(x + 1, 0),
                  colors: [glow, deep, shine, deep, glow],
                  stops: const [0, 0.35, 0.5, 0.65, 1],
                ).createShader(r),
                child: child,
              );
            },
            child: Text(
              widget.title,
              maxLines: 1,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
                shadows: [
                  Shadow(
                      color: glow.withValues(alpha: dark ? 0.6 : 0.25),
                      blurRadius: 12),
                ],
              ),
            ),
          ),
          if (widget.who.isNotEmpty)
            Flexible(
              child: Text(
                widget.who,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: p.textSecondary,
                ),
              ),
            ),
          const SizedBox(width: 6),
          Text(s.emoji, style: const TextStyle(fontSize: 18)),
        ],
      ),
    );
  }
}
