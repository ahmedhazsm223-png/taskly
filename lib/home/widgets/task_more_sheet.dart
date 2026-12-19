import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/launcher/app_launcher.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';
import 'package:to_do_task/home/models/task_model.dart';

import 'app_snack_bar.dart';
import 'share_task.dart';

/// "More" on a task: postpone (15 min, 30 min, 1 hour, tomorrow),
/// archive, share, add to the phone's calendar.
Future<void> showTaskMoreSheet(
  BuildContext context,
  AddTaskCubit cubit,
  Task task,
) {
  AppFirebase.instance.screen('task_more');
  FocusManager.instance.primaryFocus?.unfocus();
  return showAppSheet<void>(
    context,
    builder: (ctx) => _TaskMoreSheet(cubit: cubit, task: task, host: context),
  );
}

class _TaskMoreSheet extends StatelessWidget {
  const _TaskMoreSheet({
    required this.cubit,
    required this.task,
    required this.host,
  });

  final AddTaskCubit cubit;
  final Task task;

  /// The page under the sheet (for the message after the sheet closes).
  final BuildContext host;

  /// Postpone from now, or from the due time if it is still ahead.
  DateTime _from() {
    final now = DateTime.now();
    final due = task.dueDate;
    return due != null && due.isAfter(now) ? due : now;
  }

  DateTime _tomorrow() {
    final now = DateTime.now();
    final due = task.dueDate;
    // Same time tomorrow, or 9:00 AM when the task has no time.
    return DateTime(now.year, now.month, now.day + 1, due?.hour ?? 9,
        due?.minute ?? 0);
  }

  void _postpone(BuildContext context, DateTime to) {
    HapticFeedback.mediumImpact();
    cubit.postpone(task.id, to);
    Navigator.pop(context);
    final lang = Localizations.localeOf(host).languageCode;
    final when = DateFormat('EEE ', lang).add_jm().format(to);
    showAppSnackBar(host, host.tr.postponedTo(when));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final from = _from();
    final options = [
      (tr.in15m, CupertinoIcons.timer, from.add(const Duration(minutes: 15))),
      (tr.in30m, CupertinoIcons.timer, from.add(const Duration(minutes: 30))),
      (tr.in1h, CupertinoIcons.clock, from.add(const Duration(hours: 1))),
      (tr.tomorrowSameTime, CupertinoIcons.sunrise, _tomorrow()),
    ];
    final lang = Localizations.localeOf(context).languageCode;
    final fmt = DateFormat.jm(lang);

    return SheetSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: task.title,
            icon: CupertinoIcons.ellipsis,
            subtitle: tr.more,
          ),
          if (!task.isDone) ...[
            const SizedBox(height: 18),
            Text(
              tr.postponeTitle,
              style: TextStyle(
                color: p.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.3,
              children: [
                for (final (i, (label, icon, to)) in options.indexed)
                  _Pop(
                    index: i,
                    child: _PostponeTile(
                      label: label,
                      time: fmt.format(to),
                      icon: icon,
                      onTap: () => _postpone(context, to),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          _Pop(
            index: 4,
            child: _ActionRow(
              icon: CupertinoIcons.calendar_badge_plus,
              color: const Color(0xFF0A84FF),
              label: tr.addToCalendar,
              onTap: () async {
                Navigator.pop(context);
                final ok = await AppLauncher.instance.addToCalendar(
                  title: task.title,
                  notes: task.notes,
                  at: task.dueDate,
                );
                if (!ok && host.mounted) {
                  showAppSnackBar(host, host.tr.couldNotOpen);
                }
              },
            ),
          ),
          _Pop(
            index: 5,
            child: _ActionRow(
              icon: CupertinoIcons.share,
              color: const Color(0xFF34C759),
              label: tr.share,
              onTap: () {
                Navigator.pop(context);
                shareTask(host, task);
              },
            ),
          ),
          _Pop(
            index: 6,
            child: _ActionRow(
              icon: CupertinoIcons.archivebox,
              color: const Color(0xFFFF9F0A),
              label: tr.archive,
              onTap: () {
                HapticFeedback.mediumImpact();
                Navigator.pop(context);
                cubit.archive(task.id);
                showAppSnackBar(
                  host,
                  host.tr.taskArchived,
                  actionLabel: host.tr.undo,
                  onAction: () => cubit.unarchive(task.id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Fades and lifts its child in, one after another ([index]).
class _Pop extends StatelessWidget {
  const _Pop({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 280 + index * 55),
        curve: Curves.easeOutCubic,
        builder: (_, v, c) => Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: c),
        ),
        child: child,
      );
}

class _PostponeTile extends StatelessWidget {
  const _PostponeTile({
    required this.label,
    required this.time,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String time;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.chip,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(icon, size: 20, color: const Color(0xFF5E5CE6)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      time,
                      style: TextStyle(color: p.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.chip,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
                Icon(CupertinoIcons.chevron_forward,
                    size: 16, color: p.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
