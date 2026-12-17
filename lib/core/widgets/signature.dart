import 'package:flutter/material.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';

/// "Developed by" and the developer's name in handwriting. The name is
/// "written" from start to end like a pen signing, then a line is drawn
/// under it.
class DeveloperSignature extends StatefulWidget {
  const DeveloperSignature({super.key});

  @override
  State<DeveloperSignature> createState() => _DeveloperSignatureState();
}

class _DeveloperSignatureState extends State<DeveloperSignature>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final write = CurvedAnimation(
      parent: _c,
      curve: const Interval(0, 0.8, curve: Curves.easeInOutCubic),
    );
    final line = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.65, 1, curve: Curves.easeOutCubic),
    );

    return Column(
      children: [
        Text(
          tr.developedBy,
          style: TextStyle(
            color: p.textSecondary,
            fontSize: 12,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 2),
        AnimatedBuilder(
          animation: _c,
          builder: (_, child) => ShaderMask(
            // A soft edge moves across the name: it appears as if written.
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) {
              final v = write.value;
              return LinearGradient(
                begin: rtl ? Alignment.centerRight : Alignment.centerLeft,
                end: rtl ? Alignment.centerLeft : Alignment.centerRight,
                colors: const [Colors.white, Colors.white, Colors.transparent],
                stops: [0, v, (v + 0.08).clamp(0, 1)],
              ).createShader(r);
            },
            child: child,
          ),
          child: Text(
            tr.developerName,
            style: TextStyle(
              fontFamily: tr.isAr ? 'SignatureAr' : 'Signature',
              fontSize: tr.isAr ? 34 : 44,
              height: 1.25,
              color: p.textPrimary,
            ),
          ),
        ),
        AnimatedBuilder(
          animation: line,
          builder: (_, __) => Container(
            width: 120 * line.value,
            height: 2,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(1),
              gradient: LinearGradient(colors: [
                p.textPrimary.withValues(alpha: 0),
                p.textPrimary.withValues(alpha: 0.5),
                p.textPrimary.withValues(alpha: 0),
              ]),
            ),
          ),
        ),
      ],
    );
  }
}
