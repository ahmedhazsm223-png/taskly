import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/holidays/holidays.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/home/models/task_category.dart';
import 'package:to_do_task/home/models/task_model.dart';

import 'circle_button.dart';
import 'attachments.dart';
import 'priority.dart';
import 'share_task.dart';
import 'step_reminder_sheet.dart';
import 'task_action.dart';
import 'task_check.dart';
import 'voice_note.dart';

/// One task. Swipe for Edit / Delete, tap the circle to complete.
class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.colorPickerOpen,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    required this.onColorButton,
    required this.onColorPicked,
    this.onSubtaskToggle,
    this.onPin,
    this.onMore,
  });

  final Task task;
  final bool colorPickerOpen;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onColorButton;
  final ValueChanged<int> onColorPicked;

  /// Tick / untick a checklist item (its id).
  final ValueChanged<String>? onSubtaskToggle;

  /// Pin / unpin (a swipe action). Null = no Pin button.
  final VoidCallback? onPin;

  /// "More": postpone, archive, share… Null = a plain Share button.
  final VoidCallback? onMore;

  static const _duration = Duration(milliseconds: 300);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Holidays.instance,
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final done = task.isDone;
    // Ramadan, Eid, New Year: tasks without their own color get the
    // season's golden glow.
    final season = Holidays.instance.seasonOn(DateTime.now());
    final festive = task.colorIndex == 0 && season != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent =
        festive ? season.ink(dark: isDark) : p.accent(task.colorIndex);
    final category = TaskCategory.byId(task.categoryId);

    // A color from the palette dresses the card without covering it: a
    // rounded color bar, a soft light in the corner, a thin colored border
    // and a glow (all softer when done).
    final tinted = task.colorIndex != 0 || festive;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = done ? p.surface.withValues(alpha: 0.5) : p.surface;

    return AnimatedContainer(
      duration: _duration,
      curve: Curves.easeOut,
      margin: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        // Completed tasks sink back: flatter, see-through, thin border.
        color: base,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: tinted
              ? accent.withValues(alpha: done ? 0.2 : 0.4)
              : (done ? p.border : Colors.transparent),
          width: tinted ? 1.2 : 1,
        ),
        boxShadow: done
            ? const []
            : tinted
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: dark ? 0.22 : 0.16),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : p.shadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Slidable(
          key: ValueKey(task.id),
          endActionPane: ActionPane(
            motion: const StretchMotion(),
            extentRatio: onPin == null ? _paneWidth : _paneWidthWithPin,
            children: [
              if (onPin != null)
                _SwipeAction(
                  icon: task.pinned
                      ? CupertinoIcons.pin_slash
                      : CupertinoIcons.pin_fill,
                  label: task.pinned ? tr.unpin : tr.pin,
                  background: const Color(0xFFFF9F0A),
                  foreground: Colors.white,
                  delay: 0,
                  onTap: (slidable) {
                    HapticFeedback.selectionClick();
                    slidable?.close();
                    onPin!();
                  },
                ),
              _SwipeAction(
                icon: CupertinoIcons.pencil,
                label: tr.edit,
                background: p.chip,
                foreground: p.textPrimary,
                delay: onPin == null ? 0 : 0.1,
                wiggle: onPin == null,
                onTap: (slidable) {
                  slidable?.close();
                  onEdit();
                },
              ),
              _SwipeAction(
                icon: onMore == null
                    ? CupertinoIcons.share
                    : CupertinoIcons.ellipsis,
                label: onMore == null ? tr.share : tr.more,
                background: p.chip,
                foreground: p.textPrimary,
                delay: onPin == null ? 0.15 : 0.2,
                onTap: (slidable) {
                  slidable?.close();
                  if (onMore != null) return onMore!();
                  shareTask(context, task);
                },
              ),
              _SwipeAction(
                icon: CupertinoIcons.trash,
                label: tr.delete,
                background: p.danger,
                foreground: Colors.white,
                delay: 0.3,
                onTap: (slidable) {
                  HapticFeedback.mediumImpact();
                  if (slidable == null) return onDelete();
                  // Slide the card out, shrink the gap, then delete.
                  slidable.dismiss(
                    ResizeRequest(
                      const Duration(milliseconds: 280),
                      onDelete,
                    ),
                    duration: const Duration(milliseconds: 260),
                  );
                },
              ),
              // No fixed-width gap here: the pane starts 0 px wide while it
              // opens, and a fixed width would overflow.
            ],
          ),
          child: Stack(
            children: [
              if (tinted) ...[
                // Soft light from the top corner.
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: AlignmentDirectional.topStart
                              .resolve(Directionality.of(context)),
                          radius: 1.3,
                          colors: [
                            accent.withValues(
                                alpha: (dark ? 0.20 : 0.13) * (done ? 0.4 : 1)),
                            accent.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Rounded color bar on the side.
                PositionedDirectional(
                  start: 5,
                  top: 16,
                  bottom: 16,
                  child: AnimatedContainer(
                    duration: _duration,
                    width: 4,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: done ? 0.4 : 1),
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: done
                          ? null
                          : [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.6),
                                blurRadius: 6,
                              ),
                            ],
                    ),
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(6, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (colorPickerOpen) _colorPicker(p),
                    Row(
                      children: [
                        TaskCheck(
                          value: done,
                          color: accent,
                          checkColor: festive
                              ? (isDark
                                  ? const Color(0xFF1B1F4B)
                                  : Colors.white)
                              : task.colorIndex == 0
                                  ? p.onPrimary
                                  : Colors.white,
                          onChanged: (v) {
                            if (v) HapticFeedback.lightImpact();
                            onToggle(v);
                          },
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AnimatedDefaultTextStyle(
                                duration: _duration,
                                style: TextStyle(
                                  color: done ? p.textSecondary : p.textPrimary,
                                  decoration: done
                                      ? TextDecoration.lineThrough
                                      : TextDecoration.none,
                                  decorationColor: p.textSecondary,
                                  decorationThickness: 2,
                                  fontWeight:
                                      done ? FontWeight.w400 : FontWeight.w600,
                                  fontSize: 16,
                                  fontFamily: DefaultTextStyle.of(context)
                                      .style
                                      .fontFamily,
                                ),
                                child: Text(task.title),
                              ),
                              if (task.notes.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  task.notes,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.3,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (task.pinned && !done)
                                    _Chip(
                                      icon: CupertinoIcons.pin_fill,
                                      iconColor: const Color(0xFFFF9F0A),
                                      label: tr.pinned,
                                      strong: true,
                                    ),
                                  if (task.priority != TaskPriority.none &&
                                      !done)
                                    _Chip(
                                      icon: CupertinoIcons.flag_fill,
                                      iconColor: priorityColor(task.priority),
                                      label: priorityName(tr, task.priority),
                                      strong: true,
                                    ),
                                  if (category != null)
                                    _Chip(
                                      icon: category.icon,
                                      iconColor: category.color,
                                      label: tr.categoryName(category.id),
                                    ),
                                  if (task.everyDay)
                                    _Chip(
                                      icon: CupertinoIcons.arrow_2_circlepath,
                                      label: repeatText(context, task),
                                      strong: true,
                                    ),
                                  if (task.dueDate != null)
                                    _Chip(
                                      icon: task.alarm
                                          ? CupertinoIcons.alarm_fill
                                          : CupertinoIcons.bell,
                                      label: [
                                        if (task.isOverdue) tr.overdue,
                                        formatDue(context, task.dueDate!),
                                        if (task.repeatMinutes != null)
                                          '🔁 ${tr.every(task.repeatMinutes!)}',
                                      ].join(' · '),
                                      danger: task.isOverdue,
                                    )
                                  else if (!task.everyDay)
                                    Text(
                                      formatDue(context, task.createdAt,
                                          withTime: false),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  AnimatedSwitcher(
                                    duration: _duration,
                                    transitionBuilder: (c, a) => FadeTransition(
                                      opacity: a,
                                      child:
                                          ScaleTransition(scale: a, child: c),
                                    ),
                                    child: done
                                        ? _Chip(
                                            key: const ValueKey('done'),
                                            label: tr.completed,
                                            strong: true,
                                          )
                                        : const SizedBox.shrink(
                                            key: ValueKey('open'),
                                          ),
                                  ),
                                ],
                              ),
                              if (task.action != null && !task.isDone) ...[
                                const SizedBox(height: 10),
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TaskActionButton(action: task.action!),
                                ),
                              ],
                              if (task.attachments.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                AttachmentStrip(items: task.attachments),
                              ],
                              if (task.voice != null) ...[
                                const SizedBox(height: 8),
                                VoicePlayer(
                                  key: ValueKey(task.voice!.path),
                                  note: task.voice!,
                                  compact: true,
                                ),
                              ],
                              if (task.subtasks.isNotEmpty)
                                _Checklist(
                                  task: task,
                                  onToggle: onSubtaskToggle,
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        CircleButton(
                          icon: tinted
                              ? CupertinoIcons.paintbrush_fill
                              : CupertinoIcons.paintbrush,
                          onTap: onColorButton,
                          size: 36,
                          flat: true,
                        ),
                      ],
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

  Widget _colorPicker(AppPalette p) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Row(
        children: List.generate(AppPalette.taskAccents.length, (index) {
          final selected = task.colorIndex == index;
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: GestureDetector(
              onTap: () => onColorPicked(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                width: selected ? 36 : 30,
                height: selected ? 36 : 30,
                decoration: BoxDecoration(
                  // The first circle means "no color": empty with a ⊘.
                  color: index == 0 ? p.chip : p.accent(index),
                  shape: BoxShape.circle,
                  boxShadow: selected && index != 0
                      ? [
                          BoxShadow(
                            color: p.accent(index).withValues(alpha: 0.5),
                            blurRadius: 10,
                          ),
                        ]
                      : null,
                  border: Border.all(
                    color: selected ? p.textPrimary : p.border,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: index == 0
                    ? Icon(
                        selected ? CupertinoIcons.checkmark : CupertinoIcons.nosign,
                        color: p.textSecondary,
                        size: selected ? 16 : 18,
                      )
                    : selected
                        ? const Icon(CupertinoIcons.checkmark,
                            color: Colors.white, size: 16)
                        : null,
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// "Today · 5:00 PM", "Tomorrow · 9:00 AM", "Mon 14 Dec · 8:00 PM".
String formatDue(BuildContext context, DateTime d, {bool withTime = true}) {
  final tr = context.tr;
  final locale = Localizations.localeOf(context).languageCode;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = day.difference(today).inDays;

  final String date = switch (diff) {
    0 => tr.today,
    1 => tr.tomorrow,
    -1 => tr.yesterday,
    _ => DateFormat('EEE d MMM', locale).format(d),
  };
  if (!withTime) return date;
  return '$date · ${DateFormat.jm(locale).format(d)}';
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    this.icon,
    this.iconColor,
    this.danger = false,
    this.strong = false,
  });

  final String label;
  final IconData? icon;
  final Color? iconColor;
  final bool danger;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = danger ? p.danger : (strong ? p.textPrimary : p.textSecondary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: danger ? p.danger.withValues(alpha: 0.12) : p.chip,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: danger ? fg : (iconColor ?? fg)),
            const SizedBox(width: 4),
          ],
          // Long labels wrap instead of running off the card.
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How much of the card the swipe buttons (Edit, Share, Delete) cover.
const _paneWidth = 0.6;
const _paneWidthWithPin = 0.8;

/// Round icon button shown when a card is swiped. It pops in with a bounce
/// as the card opens; [delay] (0..1) staggers the buttons.
class _SwipeAction extends StatelessWidget {
  const _SwipeAction({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.delay = 0,
    this.wiggle = false,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final double delay;
  final bool wiggle;
  final void Function(SlidableController? slidable) onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final slidable = Slidable.of(context);
    final animation = slidable?.animation ?? kAlwaysCompleteAnimation;

    return Expanded(
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          // How far the pane is open (0 = closed, 1 = fully open).
          final open = (animation.value.abs() / _paneWidth).clamp(0.0, 1.0);
          // Each button starts a little later than the previous one.
          final t = ((open - delay) / (1 - delay)).clamp(0.0, 1.0);
          final pop = Curves.easeOutBack.transform(t);
          final angle =
              wiggle ? (1 - Curves.elasticOut.transform(t)) * 0.6 : 0.0;

          return Opacity(
            opacity: t,
            child: Transform.scale(
              scale: 0.4 + 0.6 * pop,
              // Shrinks to fit short (one-line) cards.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Material(
                      color: background,
                      shape: const CircleBorder(),
                      elevation: 0,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => onTap(slidable),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: background.withValues(alpha: 0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Transform.rotate(
                            angle: angle,
                            child: Icon(icon, color: foreground, size: 19),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: p.textSecondary,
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
}

/// The task's steps: a small progress bar that opens into the full list.
class _Checklist extends StatefulWidget {
  const _Checklist({required this.task, this.onToggle});

  final Task task;
  final ValueChanged<String>? onToggle;

  @override
  State<_Checklist> createState() => _ChecklistState();
}

class _ChecklistState extends State<_Checklist> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final items = widget.task.subtasks;
    final done = widget.task.subtasksDone;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: "2/5 steps" + progress, tap to open / close.
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _open = !_open);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(CupertinoIcons.checkmark_square,
                      size: 14, color: p.textSecondary),
                  const SizedBox(width: 5),
                  Text(
                    tr.steps(done, items.length),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: done / items.length),
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, __) => LinearProgressIndicator(
                          value: v,
                          minHeight: 4,
                          backgroundColor: p.chip,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: Icon(CupertinoIcons.chevron_down,
                        size: 14, color: p.textSecondary),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity)
                : Column(
                    children: [
                      for (final st in items)
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: widget.onToggle == null
                              ? null
                              : () {
                                  HapticFeedback.lightImpact();
                                  widget.onToggle!(st.id);
                                },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  transitionBuilder: (c, a) =>
                                      ScaleTransition(scale: a, child: c),
                                  child: Icon(
                                    st.isDone
                                        ? CupertinoIcons
                                            .check_mark_circled_solid
                                        : CupertinoIcons.circle,
                                    key: ValueKey(st.isDone),
                                    size: 18,
                                    color:
                                        st.isDone ? p.textPrimary : p.textHint,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    st.title,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: st.isDone
                                          ? p.textSecondary
                                          : p.textPrimary,
                                      decoration: st.isDone
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                ),
                                if (st.time != null)
                                  StepTimeChip(step: st, compact: true),
                                if (st.action != null)
                                  StepActionIcon(
                                    action: st.action,
                                    onTap: () =>
                                        runTaskAction(context, st.action!),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// "Every day", "Mon, Thu" or "Monthly · 17".
String repeatText(BuildContext context, Task t) {
  final tr = context.tr;
  if (t.isMonthly) return '${tr.repeatMonthly} · ${t.monthDay}';
  if (t.isWeekly) {
    final lang = Localizations.localeOf(context).languageCode;
    final days = [...t.weekdays]..sort();
    // 2024-01-01 was a Monday.
    return days
        .map((d) => DateFormat('EEE', lang).format(DateTime(2024, 1, d)))
        .join(tr.isAr ? '، ' : ', ');
  }
  return tr.everyDay;
}
