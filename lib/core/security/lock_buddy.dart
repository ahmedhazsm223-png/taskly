import 'dart:math';

import 'package:flutter/material.dart';

/// How the panda feels.
enum BuddyMood { idle, happy, sad }

/// A calm, stylish panda above the PIN dots, drawn in code (no images):
///  * while you type a hidden PIN it covers ONE eye with a paw: the eye on
///    the side of the dot you are typing ([coverSide] -1 left, 1 right),
///    and peeks at the dot with the other eye,
///  * its eyes follow the dot of each number ([look] -1..1),
///  * when the PIN is right it smiles and gold sparkles shine,
///  * when it is wrong it looks down, shakes its head and a tear falls,
///  * with [peeking] on (PIN shown) it looks through binoculars,
///  * with [camera] on (face / fingerprint unlock) it holds up a camera,
///    and when that unlock works the flash goes off.
class LockBuddy extends StatefulWidget {
  const LockBuddy({
    super.key,
    required this.look,
    required this.mood,
    required this.peeking,
    this.coverSide = 0,
    this.camera = false,
    this.size = 130,
  });

  final bool camera;

  /// Where it looks: -1 = first dot (left), 1 = last dot, null = at you.
  final double? look;
  final BuddyMood mood;
  final bool peeking;

  /// Which eye a paw covers: -1 left, 1 right, 0 none.
  final int coverSide;
  final double size;

  @override
  State<LockBuddy> createState() => _LockBuddyState();
}

class _LockBuddyState extends State<LockBuddy> with TickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 160),
  );
  // Smile + sparkles (happy) or head shake + tear (sad).
  late final AnimationController _react = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat(reverse: true);
  final _rand = Random();
  bool _alive = true;

  @override
  void initState() {
    super.initState();
    _blinkLoop();
  }

  Future<void> _blinkLoop() async {
    while (_alive) {
      await Future<void>.delayed(
          Duration(milliseconds: 2400 + _rand.nextInt(2800)));
      if (!_alive || !mounted) return;
      if (widget.mood != BuddyMood.idle || widget.peeking) continue;
      await _blink.forward(from: 0);
      if (!_alive || !mounted) return;
      await _blink.reverse();
    }
  }

  @override
  void didUpdateWidget(LockBuddy old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood && widget.mood != BuddyMood.idle) {
      _react.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _alive = false;
    _blink.dispose();
    _react.dispose();
    _breath.dispose();
    super.dispose();
  }

  /// Animates one number smoothly to [end].
  Widget _tween(
          double end, int ms, Curve curve, Widget Function(double v) builder) =>
      TweenAnimationBuilder<double>(
        tween: Tween(end: end),
        duration: Duration(milliseconds: ms),
        curve: curve,
        builder: (_, v, __) => builder(v),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return Semantics(
      excludeSemantics: true,
      child: _tween(widget.look ?? 0, 280, Curves.easeOutCubic, (look) {
        return _tween(widget.look == null ? 0 : 1, 250, Curves.easeOut, (down) {
          return _tween(widget.peeking ? 1 : 0, 450, Curves.easeOutBack,
              (peek) {
            return _tween(
                widget.coverSide == -1 ? 1 : 0, 340, Curves.easeOutBack,
                (coverL) {
              return _tween(
                  widget.coverSide == 1 ? 1 : 0, 340, Curves.easeOutBack,
                  (coverR) {
                return _tween(widget.camera ? 1 : 0, 420, Curves.easeOutBack,
                    (cam) {
                  return AnimatedBuilder(
                    animation: Listenable.merge([_blink, _react, _breath]),
                    builder: (_, __) {
                      final r = _react.value;
                      var dx = 0.0, dy = 0.0, tilt = 0.0;
                      if (widget.mood == BuddyMood.happy) {
                        // One small, proud nod up.
                        dy = -sin(r * pi) * s * 0.05;
                      } else if (widget.mood == BuddyMood.sad) {
                        dx = sin(r * pi * 6) * s * 0.04 * (1 - r);
                        tilt = sin(r * pi * 6) * 0.05 * (1 - r);
                      }
                      return SizedBox(
                        width: s,
                        height: s,
                        child: Transform.translate(
                          offset: Offset(dx, dy),
                          child: Transform.rotate(
                            angle: tilt,
                            child: CustomPaint(
                              painter: _PandaPainter(
                                look: look,
                                down: down,
                                blink: _blink.value,
                                mood: widget.mood,
                                react: r,
                                peek: peek.clamp(0.0, 1.2),
                                coverL: coverL.clamp(0.0, 1.15),
                                coverR: coverR.clamp(0.0, 1.15),
                                breath: _breath.value,
                                cam: cam.clamp(0.0, 1.15),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                });
              });
            });
          });
        });
      }),
    );
  }
}

class _PandaPainter extends CustomPainter {
  _PandaPainter({
    required this.look,
    required this.down,
    required this.blink,
    required this.mood,
    required this.react,
    required this.peek,
    required this.coverL,
    required this.coverR,
    required this.breath,
    required this.cam,
  });

  final double look, down, blink, react, peek, coverL, coverR, breath, cam;
  final BuddyMood mood;

  static const _white = Color(0xFFF3F3F6);
  static const _shade = Color(0xFFCFD0D8);
  static const _black = Color(0xFF1F2026);
  static const _black2 = Color(0xFF34353D);
  static const _iris = Color(0xFF3B2A20);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    // Head a little wider than tall: calmer, less "baby" shape.
    final c = Offset(s / 2, s * 0.47);
    final hw = s * 0.36; // half width
    final hh = s * 0.33; // half height (rounder = cuter)

    // Keep arms inside the panda's box (no arm hanging over the text).
    canvas.clipRect(Offset.zero & size);
    _shoulders(canvas, s, c, hw);
    _ears(canvas, c, hw, hh);

    final headRect = Rect.fromCenter(center: c, width: hw * 2, height: hh * 2);
    canvas.drawOval(
      headRect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.25, -0.55),
          radius: 1.05,
          colors: [Colors.white, _white, _shade],
          stops: [0, 0.6, 1],
        ).createShader(headRect),
    );

    // Soft pink cheeks.
    final blush = mood == BuddyMood.happy ? 0.55 : 0.32;
    for (final side in [-1.0, 1.0]) {
      final at = c + Offset(side * hw * 0.66, hh * 0.32);
      final r = Rect.fromCenter(center: at, width: hw * 0.3, height: hh * 0.17);
      canvas.drawOval(
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFFFF8FA3).withValues(alpha: blush),
            const Color(0xFFFF8FA3).withValues(alpha: 0),
          ]).createShader(r),
      );
    }
    _muzzle(canvas, c, hw, hh);
    _eyes(canvas, c, hw, hh);
    if (mood == BuddyMood.sad) _tear(canvas, c, hw, hh);
    _paws(canvas, s, c, hw, hh);
    if (peek > 0.01) _binoculars(canvas, s, c, hw, hh);
    if (cam > 0.01) _camera(canvas, s, c, hw, hh);
    if (mood == BuddyMood.happy) _sparkles(canvas, c, hw, hh);
  }

  void _shoulders(Canvas canvas, double s, Offset c, double hw) {
    final top = c.dy + s * 0.22 - breath * s * 0.006;
    final body = Path()
      ..moveTo(s * 0.12, s)
      ..quadraticBezierTo(s * 0.14, top, s * 0.5, top)
      ..quadraticBezierTo(s * 0.86, top, s * 0.88, s)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_black2, _black],
        ).createShader(Rect.fromLTWH(0, top, s, s - top)),
    );
    // White chest band, like a real panda.
    final chest = Path()
      ..moveTo(s * 0.33, s)
      ..quadraticBezierTo(s * 0.36, top + s * 0.04, s * 0.5, top + s * 0.03)
      ..quadraticBezierTo(s * 0.64, top + s * 0.04, s * 0.67, s)
      ..close();
    canvas.drawPath(chest, Paint()..color = _white);
  }

  void _ears(Canvas canvas, Offset c, double hw, double hh) {
    for (final side in [-1.0, 1.0]) {
      final e = c + Offset(side * hw * 0.78, -hh * 0.86);
      canvas.drawCircle(
          e, hw * 0.33, Paint()..color = Colors.white.withValues(alpha: 0.16));
      canvas.drawCircle(e, hw * 0.3, Paint()..color = _black);
      canvas.drawCircle(e + Offset(-side * hw * 0.03, hw * 0.04), hw * 0.13,
          Paint()..color = _black2);
    }
  }

  void _muzzle(Canvas canvas, Offset c, double hw, double hh) {
    final m = c + Offset(0, hh * 0.42);
    // Soft grey muzzle.
    final rect =
        Rect.fromCenter(center: m, width: hw * 0.78, height: hh * 0.62);
    canvas.drawOval(
      rect,
      Paint()
        ..shader = const RadialGradient(
          colors: [Colors.white, Color(0xFFE4E4EA)],
        ).createShader(rect),
    );
    // Rounded triangle nose with a shine.
    final n = m + Offset(0, -hh * 0.14);
    final w = hw * 0.13, h = hh * 0.11;
    final nose = Path()
      ..moveTo(n.dx - w, n.dy - h * 0.6)
      ..quadraticBezierTo(n.dx, n.dy - h * 1.1, n.dx + w, n.dy - h * 0.6)
      ..quadraticBezierTo(n.dx + w * 0.9, n.dy + h * 0.2, n.dx, n.dy + h * 0.7)
      ..quadraticBezierTo(
          n.dx - w * 0.9, n.dy + h * 0.2, n.dx - w, n.dy - h * 0.6)
      ..close();
    canvas.drawPath(nose, Paint()..color = _black);
    canvas.drawOval(
        Rect.fromCenter(
            center: n + Offset(-w * 0.3, -h * 0.45),
            width: w * 0.6,
            height: h * 0.35),
        Paint()..color = Colors.white.withValues(alpha: 0.5));

    // Mouth: a calm line under the nose.
    final line = Paint()
      ..color = _black
      ..style = PaintingStyle.stroke
      ..strokeWidth = hw * 0.035
      ..strokeCap = StrokeCap.round;
    final mo = n + Offset(0, h * 0.7);
    canvas.drawLine(mo, mo + Offset(0, hh * 0.09), line);
    final y = mo.dy + hh * 0.09;
    final width = hw * (mood == BuddyMood.happy ? 0.2 : 0.14);
    final curve = switch (mood) {
      BuddyMood.happy =>
        hh * 0.12 * Curves.easeOut.transform(react.clamp(0, 1)) + hh * 0.05,
      BuddyMood.sad => -hh * 0.07,
      BuddyMood.idle => hh * 0.04,
    };
    for (final side in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(mo.dx, y)
          ..quadraticBezierTo(mo.dx + side * width * 0.5, y + curve,
              mo.dx + side * width, y + curve * 0.3),
        line,
      );
    }
  }

  void _eyes(Canvas canvas, Offset c, double hw, double hh) {
    for (final side in [-1.0, 1.0]) {
      final e = c + Offset(side * hw * 0.4, -hh * 0.08);
      // Tear-shaped black patch, slanting down to the outside.
      canvas.save();
      canvas.translate(e.dx, e.dy + hh * 0.06);
      canvas.rotate(side * -0.55);
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset.zero, width: hw * 0.4, height: hh * 0.62),
        Paint()..color = _black,
      );
      canvas.restore();

      if (mood == BuddyMood.happy) {
        // Calm closed eyes, smiling.
        canvas.drawArc(
          Rect.fromCenter(
              center: e + Offset(0, hh * 0.04),
              width: hw * 0.2,
              height: hh * 0.16),
          pi * 1.1,
          pi * 0.8,
          false,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.9)
            ..style = PaintingStyle.stroke
            ..strokeWidth = hw * 0.04
            ..strokeCap = StrokeCap.round,
        );
        continue;
      }
      final open = (1 - blink).clamp(0.08, 1.0);
      canvas.save();
      canvas.translate(e.dx, e.dy);
      canvas.scale(1, open);
      // Dark, real panda eye with a thin light ring and a shine.
      final p = Offset(look * hw * 0.06,
          down * hh * 0.05 + (mood == BuddyMood.sad ? hh * 0.05 : 0));
      // Big shiny eyes (cuter).
      canvas.drawCircle(
          p, hw * 0.135, Paint()..color = Colors.white.withValues(alpha: 0.9));
      canvas.drawCircle(p, hw * 0.115, Paint()..color = _iris);
      canvas.drawCircle(p, hw * 0.07, Paint()..color = Colors.black);
      canvas.drawCircle(p + Offset(-hw * 0.04, -hw * 0.045), hw * 0.038,
          Paint()..color = Colors.white);
      canvas.drawCircle(p + Offset(hw * 0.04, hw * 0.04), hw * 0.018,
          Paint()..color = Colors.white.withValues(alpha: 0.8));
      canvas.restore();

      if (mood == BuddyMood.sad) {
        canvas.drawLine(
          e + Offset(-side * hw * 0.04, -hh * 0.42),
          e + Offset(side * hw * 0.16, -hh * 0.33),
          Paint()
            ..color = _black
            ..strokeWidth = hw * 0.04
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  /// Each paw rests on the shoulder and rises to cover its own eye.
  void _paws(Canvas canvas, double s, Offset c, double hw, double hh) {
    for (final side in [-1.0, 1.0]) {
      final v = side < 0 ? coverL : coverR;
      if (v <= 0.01) continue;
      final rest = Offset(c.dx + side * hw * 0.55, s * 1.08);
      final eye = c + Offset(side * hw * 0.4, -hh * 0.06);
      final o = Offset.lerp(rest, eye, v.clamp(0.0, 1.0))! +
          Offset(0, v > 1 ? (v - 1) * -hh * 0.3 : 0);
      // Arm from the shoulder.
      canvas.drawLine(
        rest + Offset(side * hw * 0.1, hh * 0.4),
        o,
        Paint()
          ..color = _black
          ..strokeWidth = hw * 0.42
          ..strokeCap = StrokeCap.round,
      );
      // Paw with soft pads.
      canvas.drawCircle(o, hw * 0.26, Paint()..color = _black);
      final pad = Paint()..color = const Color(0xFF4A4B55);
      canvas.drawOval(
          Rect.fromCenter(
              center: o + Offset(0, hw * 0.05),
              width: hw * 0.18,
              height: hw * 0.13),
          pad);
      for (final k in [-1.0, 0.0, 1.0]) {
        canvas.drawCircle(
            o + Offset(k * hw * 0.09, -hw * 0.1 - (k == 0 ? hw * 0.025 : 0)),
            hw * 0.038,
            pad);
      }
    }
  }

  /// Small gold sparkles that twinkle around the head.
  void _sparkles(Canvas canvas, Offset c, double hw, double hh) {
    const spots = [
      Offset(-1.15, -0.9),
      Offset(1.2, -0.75),
      Offset(-1.3, 0.1),
      Offset(1.32, 0.25),
      Offset(0.05, -1.35),
    ];
    for (var i = 0; i < spots.length; i++) {
      final local = ((react - i * 0.08) / 0.7).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final a = sin(local * pi); // grow then fade
      final at = c + Offset(spots[i].dx * hw, spots[i].dy * hh);
      final r = hw * (i.isEven ? 0.13 : 0.09) * a;
      if (i.isOdd) {
        // Small pink hearts between the gold stars.
        final h = r * 1.3;
        final heart = Path()
          ..moveTo(at.dx, at.dy + h * 0.35)
          ..cubicTo(at.dx - h * 1.1, at.dy - h * 0.35, at.dx - h * 0.45,
              at.dy - h * 1.05, at.dx, at.dy - h * 0.45)
          ..cubicTo(at.dx + h * 0.45, at.dy - h * 1.05, at.dx + h * 1.1,
              at.dy - h * 0.35, at.dx, at.dy + h * 0.35)
          ..close();
        canvas.drawPath(heart,
            Paint()..color = const Color(0xFFFF6B8A).withValues(alpha: a));
        continue;
      }
      final star = Path()
        ..moveTo(at.dx, at.dy - r)
        ..quadraticBezierTo(at.dx, at.dy, at.dx + r, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + r)
        ..quadraticBezierTo(at.dx, at.dy, at.dx - r, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - r)
        ..close();
      canvas.drawPath(
          star, Paint()..color = const Color(0xFFFFD36E).withValues(alpha: a));
    }
  }

  void _tear(Canvas canvas, Offset c, double hw, double hh) {
    final t = Curves.easeIn.transform(react);
    final start = c + Offset(hw * 0.46, hh * 0.18);
    final at = start + Offset(0, t * hh * 0.55);
    final r = hw * 0.05;
    final path = Path()
      ..moveTo(at.dx, at.dy - r * 1.8)
      ..quadraticBezierTo(at.dx + r * 1.1, at.dy - r * 0.2, at.dx, at.dy + r)
      ..quadraticBezierTo(
          at.dx - r * 1.1, at.dy - r * 0.2, at.dx, at.dy - r * 1.8);
    canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF7CC8F2).withValues(alpha: 1 - t * 0.5));
  }

  /// A small camera held in front of the face; the flash fires when happy.
  void _camera(Canvas canvas, double s, Offset c, double hw, double hh) {
    final up = (1 - cam.clamp(0.0, 1.0)) * s * 0.6;
    final o = Offset(c.dx, c.dy - hh * 0.02 + up);
    // Arms holding it from both sides.
    for (final side in [-1.0, 1.0]) {
      canvas.drawLine(
        Offset(c.dx + side * hw * 0.62, s * 1.05),
        o + Offset(side * hw * 0.5, hh * 0.15),
        Paint()
          ..color = _black
          ..strokeWidth = hw * 0.36
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(o + Offset(side * hw * 0.52, hh * 0.1), hw * 0.17,
          Paint()..color = _black);
    }
    // Body.
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: o, width: hw * 1.1, height: hh * 0.78),
      Radius.circular(hw * 0.14),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4B5058), Color(0xFF2A2D33)],
        ).createShader(body.outerRect),
    );
    // Top: shutter button and flash window.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: o + Offset(hw * 0.32, -hh * 0.44),
            width: hw * 0.2,
            height: hh * 0.1),
        Radius.circular(hw * 0.03),
      ),
      Paint()..color = const Color(0xFFE5484D),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: o + Offset(-hw * 0.34, -hh * 0.24),
            width: hw * 0.22,
            height: hh * 0.12),
        Radius.circular(hw * 0.03),
      ),
      Paint()..color = const Color(0xFFDDE3EA),
    );
    // Big lens.
    canvas.drawCircle(o + Offset(0, hh * 0.03), hw * 0.3,
        Paint()..color = const Color(0xFF15171B));
    canvas.drawCircle(o + Offset(0, hh * 0.03), hw * 0.24,
        Paint()..color = const Color(0xFF6B7682));
    final lens = o + Offset(0, hh * 0.03);
    canvas.drawCircle(
      lens,
      hw * 0.18,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF7FC4FF), Color(0xFF14365A)],
          center: Alignment(-0.35, -0.35),
        ).createShader(Rect.fromCircle(center: lens, radius: hw * 0.18)),
    );
    canvas.drawCircle(lens + Offset(-hw * 0.06, -hw * 0.06), hw * 0.045,
        Paint()..color = Colors.white.withValues(alpha: 0.9));

    // Click! A white flash from the flash window.
    if (mood == BuddyMood.happy) {
      final f = (react / 0.45).clamp(0.0, 1.0);
      if (f < 1) {
        final a = sin(f * pi);
        final at = o + Offset(-hw * 0.34, -hh * 0.24);
        canvas.drawCircle(
          at,
          hw * (0.3 + f * 1.6),
          Paint()
            ..shader = RadialGradient(colors: [
              Colors.white.withValues(alpha: 0.95 * a),
              Colors.white.withValues(alpha: 0),
            ]).createShader(
                Rect.fromCircle(center: at, radius: hw * (0.3 + f * 1.6))),
        );
      }
    }
  }

  void _binoculars(Canvas canvas, double s, Offset c, double hw, double hh) {
    final up = (1 - peek.clamp(0.0, 1.0)) * s * 0.55;
    final y = c.dy - hh * 0.08 + up;
    final dx = look * hw * 0.12;
    final body = Paint()..color = const Color(0xFF2B3238);
    final ring = Paint()..color = const Color(0xFF58656F);
    for (final side in [-1.0, 1.0]) {
      final o = Offset(c.dx + side * hw * 0.4 + dx, y);
      // Arm holding it.
      canvas.drawLine(
        Offset(c.dx + side * hw * 0.62, s * 1.05),
        o + Offset(side * hw * 0.2, hh * 0.4),
        Paint()
          ..color = _black
          ..strokeWidth = hw * 0.38
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: o + Offset(0, hh * 0.1),
              width: hw * 0.46,
              height: hh * 0.62),
          Radius.circular(hw * 0.12),
        ),
        body,
      );
      canvas.drawCircle(o, hw * 0.2, ring);
      canvas.drawCircle(
        o,
        hw * 0.15,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xFF9FD8FF), Color(0xFF1C4F7A)],
            center: Alignment(-0.4, -0.4),
          ).createShader(Rect.fromCircle(center: o, radius: hw * 0.15)),
      );
      canvas.drawCircle(o + Offset(-hw * 0.05, -hw * 0.05), hw * 0.035,
          Paint()..color = Colors.white.withValues(alpha: 0.85));
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(c.dx + dx, y + hh * 0.03),
            width: hw * 0.3,
            height: hh * 0.16),
        Radius.circular(hw * 0.04),
      ),
      body,
    );
  }

  @override
  bool shouldRepaint(_PandaPainter o) =>
      o.look != look ||
      o.down != down ||
      o.blink != blink ||
      o.mood != mood ||
      o.react != react ||
      o.peek != peek ||
      o.coverL != coverL ||
      o.coverR != coverR ||
      o.breath != breath ||
      o.cam != cam;
}
