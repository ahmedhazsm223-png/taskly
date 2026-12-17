import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';
import 'package:to_do_task/home/models/task_model.dart';

enum _DailyChoice { today, forever }

/// Ticks or unticks a task. For a daily task being ticked, it first asks:
/// done just for today, or finished for good (stop repeating)?
Future<void> checkTask(
  BuildContext context,
  AddTaskCubit cubit,
  Task task,
  bool value,
) async {
  if (!value || !task.everyDay) {
    await cubit.toggleDone(task.id, value);
    return;
  }
  HapticFeedback.lightImpact();
  final choice = await showAppSheet<_DailyChoice>(
    context,
    builder: (_) => SheetSurface(child: _DailyDoneSheet(task: task)),
  );
  switch (choice) {
    case _DailyChoice.today:
      await cubit.toggleDone(task.id, true);
    case _DailyChoice.forever:
      await cubit.finishForever(task.id);
    case null:
      break; // closed: nothing changes
  }
}

class _DailyDoneSheet extends StatelessWidget {
  const _DailyDoneSheet({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final due = task.dueDate;
    final time =
        due == null ? null : DateFormat.jm(tr.isAr ? 'ar' : 'en').format(due);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: tr.dailyDoneTitle,
          icon: CupertinoIcons.repeat,
          subtitle: task.title,
        ),
        const SizedBox(height: 10),
        Text(
          tr.dailyDoneQuestion,
          style: TextStyle(fontSize: 14, color: p.textSecondary),
        ),
        const SizedBox(height: 18),
        _Option(
          index: 0,
          emoji: '☀️',
          title: tr.doneToday,
          body: tr.doneTodayBody(time),
          color: const Color(0xFFB8E986),
          onTap: () => Navigator.pop(context, _DailyChoice.today),
        ),
        // Clear space between the two choices: a thin line with "or".
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            children: [
              Expanded(child: Divider(color: p.border, height: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  tr.or,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.textHint,
                  ),
                ),
              ),
              Expanded(child: Divider(color: p.border, height: 1)),
            ],
          ),
        ),
        _Option(
          index: 1,
          emoji: '🏁',
          title: tr.stopEveryDay,
          body: tr.stopEveryDayBody,
          color: const Color(0xFFFFB4A2),
          onTap: () => Navigator.pop(context, _DailyChoice.forever),
        ),
        const SizedBox(height: 18),
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(
            foregroundColor: p.textSecondary,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          child: Text(tr.cancel,
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

/// A big soft card: emoji in a colored circle, title, one line of help.
/// Slides up and fades in, one after the other.
class _Option extends StatefulWidget {
  const _Option({
    required this.index,
    required this.emoji,
    required this.title,
    required this.body,
    required this.color,
    required this.onTap,
  });

  final int index;
  final String emoji;
  final String title;
  final String body;
  final Color color;
  final VoidCallback onTap;

  @override
  State<_Option> createState() => _OptionState();
}

class _OptionState extends State<_Option> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + widget.index * 120),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 24 * (1 - t)), child: child),
      ),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 140),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: widget.color.withValues(alpha: dark ? 0.14 : 0.28),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: widget.color.withValues(alpha: dark ? 0.35 : 0.6),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: dark ? 0.3 : 0.7),
                    shape: BoxShape.circle,
                  ),
                  child: Text(widget.emoji, style: const TextStyle(fontSize: 22)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.body,
                        style: TextStyle(fontSize: 13, color: p.textSecondary),
                      ),
                    ],
                  ),
                ),
                Icon(CupertinoIcons.chevron_forward,
                    size: 18, color: p.textHint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
