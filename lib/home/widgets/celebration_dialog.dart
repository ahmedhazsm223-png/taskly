import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';

/// Confetti + "All done!" card. Closes on tap or after a few seconds.
Future<void> showCelebration(BuildContext context) {
  HapticFeedback.mediumImpact();
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Celebration',
    barrierColor: Colors.black.withValues(alpha: 0.35),
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (_, __, ___) => const _CelebrationView(),
    transitionBuilder: (_, anim, __, child) =>
        FadeTransition(opacity: anim, child: child),
  );
}

class _CelebrationView extends StatefulWidget {
  const _CelebrationView();

  @override
  State<_CelebrationView> createState() => _CelebrationViewState();
}

class _CelebrationViewState extends State<_CelebrationView>
    with TickerProviderStateMixin {
  late final AnimationController _confetti = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..forward();

  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  late final List<_Particle> _particles;
  Timer? _autoClose;

  @override
  void initState() {
    super.initState();
    final rnd = Random();
    _particles = List.generate(140, (_) => _Particle.random(rnd));
    _autoClose = Timer(const Duration(milliseconds: 4200), _close);
  }

  void _close() {
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  void dispose() {
    _autoClose?.cancel();
    _confetti.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final card = CurvedAnimation(parent: _pop, curve: Curves.elasticOut);
    final tick = CurvedAnimation(
      parent: _pop,
      curve: const Interval(0.3, 1, curve: Curves.elasticOut),
    );

    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _close,
        child: Stack(
          children: [
            Center(
              child: ScaleTransition(
                scale: card,
                child: Container(
                  width: 290,
                  padding: const EdgeInsets.fromLTRB(28, 32, 28, 24),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: p.shadow,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          color: p.primary,
                          shape: BoxShape.circle,
                        ),
                        child: ScaleTransition(
                          scale: tick,
                          child: Icon(
                            Icons.check_rounded,
                            size: 48,
                            color: p.onPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        tr.allDoneTitle,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tr.allDoneBody,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: p.primary,
                            foregroundColor: p.onPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: _close,
                          child: Text(
                            tr.awesome,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Confetti on top of everything, ignoring touches.
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _confetti,
                  builder: (_, __) => CustomPaint(
                    painter: _ConfettiPainter(_particles, _confetti.value),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Particle {
  _Particle.random(Random r)
      : x = r.nextDouble(),
        delay = r.nextDouble() * 0.35,
        speed = 0.9 + r.nextDouble() * 0.6,
        drift = (r.nextDouble() - 0.5) * 0.3,
        wobble = 1 + r.nextDouble() * 3,
        size = 6 + r.nextDouble() * 7,
        spin = (r.nextDouble() - 0.5) * 16,
        isCircle = r.nextDouble() < 0.3,
        color = _colors[r.nextInt(_colors.length)];

  static final List<Color> _colors = [
    ...AppPalette.taskAccents.skip(1),
    const Color(0xFF9E9E9E),
  ];

  final double x, delay, speed, drift, wobble, size, spin;
  final bool isCircle;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.particles, this.progress);

  final List<_Particle> particles;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final pt in particles) {
      final t = ((progress - pt.delay) / (1 - pt.delay)).clamp(0.0, 1.0);
      if (t <= 0) continue;

      final dx =
          (pt.x + pt.drift * t + sin(t * pi * pt.wobble) * 0.03) * size.width;
      final dy = (-0.05 + t * pt.speed) * size.height;
      final opacity = t > 0.8 ? (1 - t) / 0.2 : 1.0;

      paint.color = pt.color.withValues(alpha: opacity);
      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(t * pt.spin);
      if (pt.isCircle) {
        canvas.drawCircle(Offset.zero, pt.size / 2.4, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: pt.size,
              height: pt.size * 0.5,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.progress != progress;
}
