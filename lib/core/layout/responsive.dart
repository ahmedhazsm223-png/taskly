import 'package:flutter/material.dart';

/// Small helpers that keep the app looking right on every screen:
/// small phones, big phones, tablets, and landscape.
///
///  * [maxContentWidth]: on wide screens the content stays in a centered
///    column instead of stretching edge to edge.
///  * [isShort]: true for phones in landscape. Screens hide big decorations
///    to leave room for the list.
///  * [clampTextScale]: respects the user's font size, but caps it so the
///    layout never breaks.
abstract final class Responsive {
  static const double maxContentWidth = 600;

  static bool isShort(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 500;

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 700;

  /// Use in MaterialApp.builder.
  static Widget clampTextScale(BuildContext context, Widget? child) {
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        textScaler: mq.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.3,
        ),
      ),
      child: child ?? const SizedBox.shrink(),
    );
  }
}

/// Centers [child] and limits its width to [maxWidth].
class MaxWidthBox extends StatelessWidget {
  const MaxWidthBox({
    super.key,
    required this.child,
    this.maxWidth = Responsive.maxContentWidth,
    this.alignment = Alignment.topCenter,
  });

  final Widget child;
  final double maxWidth;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
