import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/home/models/task_category.dart';
import 'package:to_do_task/home/models/task_model.dart';

/// Home: big soft cards, one per category in use, with "5 Tasks" and a
/// large icon. Tap a card to show only its tasks.
class CategoryCards extends StatelessWidget {
  const CategoryCards({
    super.key,
    required this.tasks,
    required this.selectedId,
    required this.onSelect,
  });

  final List<Task> tasks;
  final String? selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final used = [
      for (final c in TaskCategory.all)
        if (tasks.any((t) => t.categoryId == c.id)) c,
    ];
    if (used.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: used.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final c = used[i];
          final mine = tasks.where((t) => t.categoryId == c.id);
          final open = mine.where((t) => !t.isDone).length;
          final on = selectedId == c.id;
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onSelect(c.id);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              width: 150,
              decoration: BoxDecoration(
                color: c.color.withValues(alpha: dark ? 0.20 : 0.26),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: on ? c.color : Colors.transparent,
                  width: 2,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  // Big icon peeking from the corner, like a picture.
                  PositionedDirectional(
                    end: -8,
                    bottom: -10,
                    child: Transform.rotate(
                      angle: -0.12,
                      child: Image.asset(
                        c.image,
                        width: 84,
                        height: 84,
                        cacheWidth: 200, // small in memory
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr.categoryName(c.id),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tr.taskCount(mine.length),
                          style: TextStyle(
                            fontSize: 13,
                            color: p.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        if (open == 0)
                          Icon(CupertinoIcons.checkmark_seal_fill,
                              size: 20, color: c.color),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Home: tasks with a checklist that are started but not finished, as
/// cards with a progress ring ("46%"), the time and days left.
class OngoingCards extends StatelessWidget {
  const OngoingCards({super.key, required this.tasks, required this.onOpen});

  final List<Task> tasks;
  final ValueChanged<Task> onOpen;

  /// Tasks that belong here.
  static List<Task> pick(List<Task> all) => [
        for (final t in all)
          if (!t.isDone &&
              t.subtasks.isNotEmpty &&
              t.subtasksDone < t.subtasks.length)
            t,
      ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    if (tasks.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 128,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: tasks.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final t = tasks[i];
          final ratio = t.subtasksDone / t.subtasks.length;
          final color =
              TaskCategory.byId(t.categoryId)?.color ?? const Color(0xFF8CCB9B);
          final daysLeft = t.dueDate == null
              ? null
              : DateUtils.dateOnly(t.dueDate!)
                  .difference(DateUtils.dateOnly(DateTime.now()))
                  .inDays;
          return GestureDetector(
            onTap: () => onOpen(t),
            child: Container(
              width: 250,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(24),
                boxShadow: p.shadow,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            if (daysLeft != null && daysLeft >= 0)
                              Container(
                                margin:
                                    const EdgeInsetsDirectional.only(start: 6),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: (daysLeft <= 1
                                          ? p.danger
                                          : const Color(0xFF7FB8E8))
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  tr.daysLeftShort(daysLeft),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tr.steps(t.subtasksDone, t.subtasks.length),
                          style:
                              TextStyle(fontSize: 13, color: p.textSecondary),
                        ),
                        const Spacer(),
                        if (t.dueDate != null)
                          Row(
                            children: [
                              Icon(CupertinoIcons.clock_fill,
                                  size: 15, color: color),
                              const SizedBox(width: 6),
                              Text(
                                MaterialLocalizations.of(context)
                                    .formatTimeOfDay(
                                        TimeOfDay.fromDateTime(t.dueDate!)),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _ProgressRing(value: ratio, color: color),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Ring that fills to [value] with the % in the middle.
class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => SizedBox.square(
        dimension: 62,
        child: CustomPaint(
          painter: _RingPainter(value: v, color: color, track: p.chip),
          child: Center(
            child: Text(
              '${(v * 100).round()}%',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.color, required this.track});

  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
        rect.deflate(3), 0, 2 * math.pi, false, paint..color = track);
    canvas.drawArc(rect.deflate(3), -math.pi / 2, 2 * math.pi * value, false,
        paint..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}
