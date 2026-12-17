import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/home/models/task_category.dart';
import 'package:to_do_task/home/models/task_model.dart';

/// One day as a timeline: hours on the left, each task with a time as a
/// colored bar at its hour, and a line showing "now". Tasks without a time
/// are listed on top as "Any time".
class DayTimeline extends StatelessWidget {
  const DayTimeline({
    super.key,
    required this.day,
    required this.tasks,
    required this.onOpen,
  });

  final DateTime day;
  final List<Task> tasks;
  final ValueChanged<Task> onOpen;

  static const double _hourHeight = 64;
  static const double _barHeight = 44;
  static const double _labelWidth = 74;

  /// Soft colors for the bars (the task's category color wins).
  static const _barColors = [
    Color(0xFF7FB8E8),
    Color(0xFFA8D5A2),
    Color(0xFFEF8A6F),
    Color(0xFFF2B85B),
    Color(0xFFB39DDB),
  ];

  static Color colorOf(Task t, int i) =>
      TaskCategory.byId(t.categoryId)?.color ??
      _barColors[i % _barColors.length];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final timed = tasks.where((t) => t.dueDate != null).toList()
      ..sort((a, b) => _minutes(a).compareTo(_minutes(b)));
    final anyTime = tasks.where((t) => t.dueDate == null).toList();

    // Hours shown: around the tasks, at least 8:00 → 18:00.
    var first = 8, last = 18;
    if (timed.isNotEmpty) {
      first = math.min(first, _minutes(timed.first) ~/ 60);
      last = math.max(last, _minutes(timed.last) ~/ 60 + 1);
    }
    final now = DateTime.now();
    final isToday =
        now.year == day.year && now.month == day.month && now.day == day.day;
    final hours = last - first + 1;

    // Bars that are close in time move right, so they don't cover each other.
    final lanes = <int>[];
    for (var i = 0; i < timed.length; i++) {
      var lane = 0;
      for (var j = 0; j < i; j++) {
        if (_minutes(timed[i]) - _minutes(timed[j]) < 42 && lanes[j] == lane) {
          lane++;
        }
      }
      lanes.add(lane);
    }

    final timeFmt = DateFormat.jm(tr.isAr ? 'ar' : 'en');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (anyTime.isNotEmpty) ...[
          Text(
            tr.anyTime,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < anyTime.length; i++)
                _Bar(
                  task: anyTime[i],
                  color: colorOf(anyTime[i], i + 2),
                  index: i,
                  onTap: () => onOpen(anyTime[i]),
                ),
            ],
          ),
          const SizedBox(height: 20),
        ],
        LayoutBuilder(
          builder: (context, box) {
            final barArea = box.maxWidth - _labelWidth;
            return SizedBox(
              height: hours * _hourHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Hour labels and faint lines.
                  for (var h = 0; h < hours; h++)
                    Positioned(
                      top: h * _hourHeight,
                      left: 0,
                      right: 0,
                      child: Row(
                        children: [
                          SizedBox(
                            width: _labelWidth,
                            child: Text(
                              timeFmt.format(DateTime(2000, 1, 1, first + h)),
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Container(height: 1, color: p.border),
                          ),
                        ],
                      ),
                    ),
                  // The tasks.
                  for (var i = 0; i < timed.length; i++)
                    PositionedDirectional(
                      top:
                          (_minutes(timed[i]) - first * 60) / 60 * _hourHeight -
                              _barHeight / 2 +
                              8,
                      start: _labelWidth + 4 + lanes[i] * 28.0,
                      width: math.max(
                        140,
                        barArea * (0.62 + 0.12 * (i % 3)) - lanes[i] * 28,
                      ),
                      child: _Bar(
                        task: timed[i],
                        color: colorOf(timed[i], i),
                        index: i,
                        time: timeFmt.format(timed[i].dueDate!),
                        onTap: () => onOpen(timed[i]),
                      ),
                    ),
                  // "Now" line with a dot.
                  if (isToday && now.hour >= first && now.hour <= last)
                    PositionedDirectional(
                      top: (now.hour * 60 + now.minute - first * 60) /
                              60 *
                              _hourHeight +
                          8 -
                          5,
                      start: _labelWidth - 6,
                      end: 0,
                      child: IgnorePointer(
                        child: Row(
                          children: [
                            const CircleAvatar(
                              radius: 5,
                              backgroundColor: Color(0xFFF2A65A),
                            ),
                            Expanded(
                              child: Container(
                                height: 1.5,
                                color: const Color(0xFFF2A65A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  /// Minutes after midnight of the task's time.
  static int _minutes(Task t) => t.dueDate!.hour * 60 + t.dueDate!.minute;
}

/// A rounded colored pill: title (crossed out when done) and time.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.task,
    required this.color,
    required this.index,
    required this.onTap,
    this.time,
  });

  final Task task;
  final Color color;
  final int index;
  final VoidCallback onTap;
  final String? time;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF1B1B1F);
    // Slides in from the side, one after another.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 450 + 70 * math.min(index, 8)),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(40 * (1 - t), 0),
          child: child,
        ),
      ),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: DayTimeline._barHeight,
          padding: const EdgeInsetsDirectional.only(start: 6, end: 16),
          decoration: BoxDecoration(
            color: task.isDone ? color.withValues(alpha: 0.45) : color,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  task.isDone
                      ? CupertinoIcons.checkmark_alt
                      : TaskCategory.byId(task.categoryId)?.icon ??
                          CupertinoIcons.circle,
                  size: 16,
                  color: ink,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    decoration: task.isDone ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              if (time != null) ...[
                const SizedBox(width: 8),
                Text(
                  time!,
                  style: TextStyle(
                    color: ink.withValues(alpha: 0.6),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
