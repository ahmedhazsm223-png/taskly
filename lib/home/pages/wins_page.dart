import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/layout/responsive.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';
import 'package:to_do_task/home/models/task_category.dart';
import 'package:to_do_task/home/models/task_model.dart';
import 'package:to_do_task/home/widgets/circle_button.dart';

/// "Today's wins": a big "+4", and the tasks finished today as a pile of
/// pastel cards. Swipe down for the next card, up for the previous one.
class WinsPage extends StatelessWidget {
  const WinsPage({super.key});

  static Route<void> route(AddTaskCubit cubit) => PageRouteBuilder(
        settings: const RouteSettings(name: 'wins'),
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, __, ___) =>
            BlocProvider.value(value: cubit, child: const WinsPage()),
        transitionsBuilder: (_, a, __, child) {
          final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: c,
            child: ScaleTransition(
              scale: Tween(begin: 0.96, end: 1.0).animate(c),
              child: child,
            ),
          );
        },
      );

  /// Tasks finished today, newest first.
  static List<Task> winsToday(List<Task> tasks) {
    final now = DateTime.now();
    return tasks
        .where((t) =>
            t.isDone &&
            t.completedAt != null &&
            DateUtils.isSameDay(t.completedAt, now))
        .toList()
      ..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final wins = winsToday(context.read<AddTaskCubit>().tasks);

    return Scaffold(
      body: SafeArea(
        child: MaxWidthBox(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CircleButton(
                    icon: CupertinoIcons.xmark,
                    onTap: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(height: 8),
                // "+4" counts up.
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: wins.length.toDouble()),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, __) => Text(
                    '+${v.round()}',
                    style: const TextStyle(
                      fontSize: 72,
                      height: 1,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFB8E986),
                      letterSpacing: -2,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  tr.winsTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  wins.isEmpty ? tr.winsEmpty : tr.winsBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: p.textSecondary),
                ),
                Expanded(
                  child: wins.isEmpty
                      ? const SizedBox.shrink()
                      : Center(child: _WinStack(tasks: wins)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WinStack extends StatefulWidget {
  const _WinStack({required this.tasks});

  final List<Task> tasks;

  @override
  State<_WinStack> createState() => _WinStackState();
}

class _WinStackState extends State<_WinStack>
    with SingleTickerProviderStateMixin {
  static const _cardHeight = 160.0;
  static const _peek = 40.0; // how much of each back card shows
  static const _maxBehind = 3;

  /// Light and dark pastel pairs.
  static const _colors = [
    (Color(0xFFE3F6E6), Color(0xFF243A2A)),
    (Color(0xFFFCEBD7), Color(0xFF3F3222)),
    (Color(0xFFF1F1F4), Color(0xFF2C2C31)),
    (Color(0xFFF8DCE6), Color(0xFF41262F)),
    (Color(0xFFDDEBFF), Color(0xFF233247)),
  ];

  int _front = 0;
  double _drag = 0;
  late final AnimationController _fly;

  @override
  void initState() {
    super.initState();
    _fly = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
  }

  int get _n => widget.tasks.length;

  @override
  void dispose() {
    _fly.dispose();
    super.dispose();
  }

  /// [dir] 1 = next (front card drops away), -1 = previous.
  Future<void> _go(int dir) async {
    if (_n < 2) {
      setState(() => _drag = 0);
      return;
    }
    HapticFeedback.selectionClick();
    if (dir > 0) {
      // Let the front card fall away, then it goes to the back.
      final from = _drag;
      _fly.value = 0;
      void tick() => setState(() => _drag = from + (260 - from) * _fly.value);
      _fly.addListener(tick);
      await _fly.forward();
      _fly.removeListener(tick);
    }
    setState(() {
      _front = (_front + dir) % _n;
      if (_front < 0) _front += _n;
      _drag = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tr = context.tr;
    final behind = math.min(_maxBehind, _n - 1);
    final height = _cardHeight + behind * _peek;

    // Back cards first, front card last (on top).
    final order = [
      for (var d = behind; d >= 0; d--) (depth: d, index: (_front + d) % _n),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onVerticalDragUpdate: (d) =>
              setState(() => _drag = math.max(-60, _drag + d.delta.dy)),
          onVerticalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (_drag > 70 || v > 600) {
              _go(1);
            } else if (_drag < -30 || v < -600) {
              _go(-1);
            } else {
              setState(() => _drag = 0);
            }
          },
          child: SizedBox(
            height: height + 20,
            width: double.infinity,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final c in order)
                  AnimatedPositioned(
                    key: ValueKey(widget.tasks[c.index].id),
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutCubic,
                    left: 10.0 * c.depth,
                    right: 10.0 * c.depth,
                    top: (behind - c.depth) * _peek +
                        (c.depth == 0 ? math.max(0, _drag) : 0),
                    height: _cardHeight,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 250),
                      opacity: c.depth == 0
                          ? (1 - (_drag / 300)).clamp(0.0, 1.0)
                          : 1,
                      child: Transform.rotate(
                        // Back cards lean a little, left and right.
                        angle: c.depth == 0
                            ? _drag / 2000
                            : (c.depth.isOdd ? -0.025 : 0.02),
                        child: _WinCard(
                          task: widget.tasks[c.index],
                          number: c.index + 1,
                          color: dark
                              ? _colors[c.index % _colors.length].$2
                              : _colors[c.index % _colors.length].$1,
                          front: c.depth == 0,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        // Dots + hint.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < math.min(_n, 8); i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _front % 8 ? 20 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: i == _front % 8
                      ? const Color(0xFFB8E986)
                      : context.palette.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
        if (_n > 1) ...[
          const SizedBox(height: 8),
          Text(
            tr.winsHint,
            style:
                TextStyle(fontSize: 12, color: context.palette.textSecondary),
          ),
        ],
      ],
    );
  }
}

class _WinCard extends StatelessWidget {
  const _WinCard({
    required this.task,
    required this.number,
    required this.color,
    required this.front,
  });

  final Task task;
  final int number;
  final Color color;
  final bool front;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Colors.white : const Color(0xFF14261A);
    final soft = ink.withValues(alpha: 0.6);
    final tr = context.tr;
    final category = TaskCategory.byId(task.categoryId);
    final done = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(task.completedAt!));

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: front ? 0.25 : 0.12),
            blurRadius: front ? 24 : 10,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 24,
                    height: 1.15,
                    fontWeight: FontWeight.w900,
                    color: ink,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                number.toString().padLeft(2, '0'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: soft,
                ),
              ),
            ],
          ),
          const Spacer(),
          Row(
            children: [
              if (category != null) ...[
                Icon(category.icon, size: 15, color: soft),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    tr.categoryName(category.id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: soft),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              const Spacer(),
              Icon(CupertinoIcons.checkmark_seal_fill, size: 16, color: soft),
              const SizedBox(width: 6),
              Text(
                tr.doneAt(done),
                style: TextStyle(fontSize: 13, color: soft),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
