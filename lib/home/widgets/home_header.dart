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
                            _Greeting(
                              key: ValueKey(season),
                              text: tr.seasonGreeting(season, name),
                              emoji: season.emoji,
                              sparkles: season.sparkles,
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
  const _Greeting({
    super.key,
    required this.text,
    this.emoji = '👋',
    this.sparkles = const [],
  });

  final String text;
  final String emoji;

  /// Festive seasons: little pictures that pop in after the greeting.
  final List<String> sparkles;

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
                  child: Text(emoji, style: const TextStyle(fontSize: 18)),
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
