import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';

/// The first screen: the Taskly logo draws itself, the name appears letter
/// by letter, then [onDone] is called.
///
/// It starts exactly like the phone's own splash (same background, same
/// black logo in the middle), so the change is not visible.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2100),
  );

  /// A part of the timeline: [from]..[to] (0..1), with a curve.
  Animation<double> _part(double from, double to,
          [Curve curve = Curves.easeOutCubic]) =>
      CurvedAnimation(parent: _c, curve: Interval(from, to, curve: curve));

  late final _pop = _part(0.0, 0.25, Curves.easeOutBack);
  late final _ring = _part(0.10, 0.50, Curves.easeInOutCubic);
  late final _check = _part(0.42, 0.62, Curves.easeOutCubic);
  late final _text = _part(0.50, 0.85);
  late final _out = _part(0.88, 1.0, Curves.easeIn);

  static const _word = 'Taskly';

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tile = dark ? Colors.white : const Color(0xFF111111);
    final mark = dark ? const Color(0xFF111111) : Colors.white;

    return Scaffold(
      backgroundColor: p.background,
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final out = _out.value;
          return Opacity(
            opacity: 1 - out,
            child: Transform.scale(
              // Leaves with a soft zoom toward the user.
              scale: 1 + 0.12 * out,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Logo: rounded tile, ring, then check mark.
                    Transform.scale(
                      scale: 0.7 + 0.3 * _pop.value,
                      child: Container(
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(
                          color: tile,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black
                                  .withValues(alpha: 0.18 * _pop.value),
                              blurRadius: 30,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: CustomPaint(
                          painter: _LogoPainter(
                            ring: _ring.value,
                            check: _check.value,
                            color: mark,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    // "Taskly": each letter rises in a little after the last.
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < _word.length; i++)
                          _letter(_word[i], i, p.textPrimary),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Opacity(
                      opacity: _text.value,
                      child: Text(
                        context.tr.tagline,
                        style: TextStyle(
                          fontSize: 14,
                          color: p.textSecondary,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _letter(String ch, int i, Color color) {
    // Each letter gets its own slice of the text animation.
    final start = i / (_word.length + 2);
    final t = ((_text.value - start) / 0.4).clamp(0.0, 1.0);
    final e = Curves.easeOutBack.transform(t);
    return Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, 18 * (1 - e)),
        child: Text(
          ch,
          style: TextStyle(
            fontSize: 38,
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
            color: color,
          ),
        ),
      ),
    );
  }
}

/// Draws the ring (0..1 of the circle) and the check mark (0..1 of its path).
class _LogoPainter extends CustomPainter {
  _LogoPainter({required this.ring, required this.check, required this.color});

  final double ring;
  final double check;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final c = size.center(Offset.zero);
    final r = size.width * 0.31;
    if (ring > 0) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2,
          2 * math.pi * ring, false, paint);
    }

    if (check > 0) {
      final w = size.width;
      final path = Path()
        ..moveTo(w * 0.36, w * 0.51)
        ..lineTo(w * 0.46, w * 0.61)
        ..lineTo(w * 0.65, w * 0.41);
      // Only the first part of the path, so it looks hand-drawn.
      final metric = path.computeMetrics().first;
      canvas.drawPath(metric.extractPath(0, metric.length * check), paint);
    }
  }

  @override
  bool shouldRepaint(_LogoPainter old) =>
      old.ring != ring || old.check != check || old.color != color;
}
