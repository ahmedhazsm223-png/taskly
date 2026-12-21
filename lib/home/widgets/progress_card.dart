import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:to_do_task/core/holidays/holidays.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';

/// "3 / 5 tasks" card with an animated progress bar.
class ProgressCard extends StatelessWidget {
  const ProgressCard({
    super.key,
    required this.done,
    required this.total,
    this.goal = 0,
    this.doneToday = 0,
  });

  final int done;
  final int total;

  /// Daily goal (0 = none) and tasks finished today.
  final int goal;
  final int doneToday;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Holidays.instance,
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final base = context.palette;
    final tr = context.tr;
    final double ratio = total == 0 ? 0 : done / total;
    final bool allDone = total > 0 && done == total;
    final now = DateTime.now();
    final season = Holidays.instance.seasonOn(now);
    final next = Holidays.instance.nextBig(now);
    // Ramadan, Eid, New Year: deep colors with a glowing bar and a lantern.
    // The card is dark then, so it uses the "done" (light-on-dark) colors.
    final festive = season != null;
    final onDark = allDone || festive;
    final p = _CardColors(base, season);

    // Festive: a plain Container. Animating between a flat color and a
    // gradient left the gradient half see-through.
    final card = AnimatedContainer(
      duration: festive ? Duration.zero : const Duration(milliseconds: 400),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: festive ? null : (allDone ? p.primary : p.surface),
        gradient: festive
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: season.gradient,
              )
            : null,
        borderRadius: BorderRadius.circular(22),
        border: festive
            ? Border.all(color: season.glow.withValues(alpha: 0.35))
            : null,
        boxShadow: festive
            ? [
                BoxShadow(
                  color: season.gradient.last.withValues(alpha: 0.45),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ]
            : p.shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      allDone ? tr.allTasksCompleted : tr.yourProgress,
                      style: TextStyle(
                        fontSize: 13,
                        color: onDark
                            ? p.onPrimary.withValues(alpha: 0.7)
                            : p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text.rich(
                      TextSpan(
                        children: [
                          WidgetSpan(
                            alignment: PlaceholderAlignment.baseline,
                            baseline: TextBaseline.alphabetic,
                            child: _CountUp(
                              value: done,
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                color: onDark ? p.onPrimary : p.textPrimary,
                              ),
                            ),
                          ),
                          TextSpan(
                            text: tr.tasksOf(total),
                            style: TextStyle(
                              fontSize: 15,
                              color: onDark
                                  ? p.onPrimary.withValues(alpha: 0.7)
                                  : p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, a) =>
                    ScaleTransition(scale: a, child: child),
                child: Container(
                  key: ValueKey(allDone),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: festive
                        ? p.glow.withValues(alpha: 0.18)
                        : allDone
                            ? p.onPrimary.withValues(alpha: 0.12)
                            : p.chip,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: allDone
                      ? Text(
                          tr.doneBadge,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: p.onPrimary,
                          ),
                        )
                      : _CountUp(
                          value: (ratio * 100).round(),
                          suffix: '%',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: festive ? p.glow : p.textPrimary,
                          ),
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _ProgressBar(
            value: ratio,
            track: onDark ? p.onPrimary.withValues(alpha: 0.15) : p.chip,
            fill: festive ? p.glow : (allDone ? p.onPrimary : p.primary),
          ),
          if (goal > 0) ...[
            const SizedBox(height: 14),
            _GoalLine(
              done: doneToday,
              goal: goal,
              onDark: onDark,
            ),
          ],
          if (next != null) ...[
            const SizedBox(height: 14),
            _Countdown(
              text: tr.countdown(
                  '${next.emoji} ${next.name(tr.isAr)}',
                  next.day
                      .difference(DateTime(now.year, now.month, now.day))
                      .inDays),
              onDark: onDark,
              glow: festive ? p.glow : null,
            ),
          ],
        ],
      ),
    );
    return card;
  }
}

/// Colors of the card: the app's own, or light-on-dark in a season.
class _CardColors {
  _CardColors(this.base, this.season);
  final AppPalette base;
  final Season? season;
  bool get _f => season != null;
  Color get glow => season?.glow ?? base.primary;
  Color get onPrimary => _f ? Colors.white : base.onPrimary;
  Color get primary => _f ? Colors.white : base.primary;
  Color get textPrimary => _f ? Colors.white : base.textPrimary;
  Color get textSecondary => _f ? Colors.white70 : base.textSecondary;
  Color get chip => _f ? Colors.white.withValues(alpha: 0.12) : base.chip;
  Color get surface => _f ? Colors.transparent : base.surface;
  List<BoxShadow> get shadow => base.shadow;
}

/// "🎆 New Year 2027 · in 11 days".
class _Countdown extends StatelessWidget {
  const _Countdown({required this.text, required this.onDark, this.glow});

  final String text;
  final bool onDark;
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: glow?.withValues(alpha: 0.16) ??
            (onDark ? p.onPrimary.withValues(alpha: 0.12) : p.chip),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: glow ?? (onDark ? p.onPrimary : p.textPrimary),
        ),
      ),
    );
  }
}

/// A number that counts up (or down) to [value] instead of jumping.
class _CountUp extends StatelessWidget {
  const _CountUp({required this.value, required this.style, this.suffix = ''});

  final int value;
  final TextStyle style;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      // Starts from 0 when the screen opens.
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text('${v.round()}$suffix', style: style),
    );
  }
}

/// The progress bar: fills from zero on open, a soft light runs across the
/// filled part, and the round end pulses gently.
class _ProgressBar extends StatefulWidget {
  const _ProgressBar({
    required this.value,
    required this.track,
    required this.fill,
  });

  final double value;
  final Color track;
  final Color fill;

  @override
  State<_ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<_ProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..addStatusListener(_again);

  /// The light runs 3 times, then rests until the progress changes.
  int _runsLeft = 3;

  void _again(AnimationStatus s) {
    if (s != AnimationStatus.completed) return;
    if (--_runsLeft > 0) _loop.forward(from: 0);
  }

  void _start() {
    _runsLeft = 3;
    _loop.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(_ProgressBar old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _start();
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 14,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: widget.value),
        duration: const Duration(milliseconds: 1100),
        curve: Curves.easeOutQuart,
        builder: (_, v, __) => AnimatedBuilder(
          animation: _loop,
          builder: (_, __) => CustomPaint(
            size: const Size(double.infinity, 14),
            painter: _BarPainter(
              value: v,
              loop: _loop.value,
              track: widget.track,
              fill: widget.fill,
            ),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.value,
    required this.loop,
    required this.track,
    required this.fill,
  });

  final double value;
  final double loop;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    const h = 8.0;
    final top = (size.height - h) / 2;
    const radius = Radius.circular(h / 2);

    // Track.
    canvas.drawRRect(
      RRect.fromLTRBR(0, top, size.width, top + h, radius),
      Paint()..color = track,
    );
    if (value <= 0) return;

    // Filled part.
    final w = math.max(h, size.width * value.clamp(0.0, 1.0));
    final bar = RRect.fromLTRBR(0, top, w, top + h, radius);
    canvas.drawRRect(bar, Paint()..color = fill);

    // A light that slides across the filled part.
    canvas.save();
    canvas.clipRRect(bar);
    final shineX = -60 + (w + 120) * loop;
    canvas.drawRect(
      Rect.fromLTWH(shineX - 40, top, 80, h),
      Paint()
        ..shader = LinearGradient(colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: 0.35),
          Colors.white.withValues(alpha: 0),
        ]).createShader(Rect.fromLTWH(shineX - 40, top, 80, h)),
    );
    canvas.restore();

    // Round end that "breathes".
    final pulse = 0.5 + 0.5 * math.sin(loop * 2 * math.pi);
    final end = Offset(w - h / 2, size.height / 2);
    canvas.drawCircle(
      end,
      h / 2 + 2 + 3 * pulse,
      Paint()..color = fill.withValues(alpha: 0.18 * (1 - pulse * 0.5)),
    );
    canvas.drawCircle(end, h / 2 + 1, Paint()..color = fill);
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.value != value ||
      old.loop != loop ||
      old.track != track ||
      old.fill != fill;
}

/// 🎯 "Daily goal · 2 of 5" with small dots; green when reached.
class _GoalLine extends StatelessWidget {
  const _GoalLine({
    required this.done,
    required this.goal,
    required this.onDark,
  });

  final int done;
  final int goal;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final reached = done >= goal;
    final fg = onDark ? p.onPrimary : p.textPrimary;
    const green = Color(0xFF34C759);
    return Row(
      children: [
        Image.asset('assets/emoji/t_goal.png',
            width: 20, height: 20, cacheWidth: 60),
        const SizedBox(width: 8),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Text(
              reached ? tr.goalReached : tr.goalProgress(done, goal),
              key: ValueKey(reached),
              style: TextStyle(
                color: reached && !onDark ? green : fg,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ),
        // One dot per task of the goal (up to 10).
        if (goal <= 10)
          Row(
            children: [
              for (var i = 0; i < goal; i++)
                AnimatedContainer(
                  duration: Duration(milliseconds: 250 + i * 40),
                  curve: Curves.easeOutBack,
                  margin: const EdgeInsetsDirectional.only(start: 4),
                  width: i < done ? 10 : 8,
                  height: i < done ? 10 : 8,
                  decoration: BoxDecoration(
                    color: i < done
                        ? green
                        : (onDark
                            ? p.onPrimary.withValues(alpha: 0.25)
                            : p.chip),
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
