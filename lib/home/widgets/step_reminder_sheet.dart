import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';
import 'package:to_do_task/home/models/task_model.dart';

/// What the step reminder sheet returns. [remove] = take the reminder off.
typedef StepReminder = ({DateTime? time, bool alarm});

/// Opens a sheet to pick a checklist step's time, and how it rings.
/// [day] is the day the step belongs to (the task's day, or today).
/// Returns null when closed without saving.
Future<StepReminder?> showStepReminder(
  BuildContext context, {
  required Subtask step,
  required DateTime day,
  required bool everyDay,
}) {
  return showAppSheet<StepReminder>(
    context,
    builder: (_) => SheetSurface(
      child: _StepReminderSheet(step: step, day: day, everyDay: everyDay),
    ),
  );
}

/// "3:30 PM" (or "15:30"), in the app's language.
String stepTimeText(BuildContext context, DateTime t) {
  final tr = context.tr;
  return MediaQuery.alwaysUse24HourFormatOf(context)
      ? DateFormat.Hm(tr.isAr ? 'ar' : 'en').format(t)
      : DateFormat.jm(tr.isAr ? 'ar' : 'en').format(t);
}

class _StepReminderSheet extends StatefulWidget {
  const _StepReminderSheet({
    required this.step,
    required this.day,
    required this.everyDay,
  });

  final Subtask step;
  final DateTime day;
  final bool everyDay;

  @override
  State<_StepReminderSheet> createState() => _StepReminderSheetState();
}

class _StepReminderSheetState extends State<_StepReminderSheet> {
  late DateTime _time = widget.step.time ?? _defaultTime();
  late bool _alarm = widget.step.alarm;

  /// Next round half hour from now.
  DateTime _defaultTime() {
    final n = DateTime.now().add(const Duration(minutes: 30));
    return DateTime(n.year, n.month, n.day, n.hour, n.minute < 30 ? 30 : 0)
        .add(Duration(hours: n.minute < 30 ? 0 : 1));
  }

  /// The chosen hour and minute on the step's day. A one-time step whose
  /// time already passed today moves to tomorrow.
  DateTime _result() {
    final d = widget.day;
    var at = DateTime(d.year, d.month, d.day, _time.hour, _time.minute);
    if (!widget.everyDay && at.isBefore(DateTime.now())) {
      at = at.add(const Duration(days: 1));
    }
    return at;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final hadTime = widget.step.time != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: tr.stepReminder,
          icon: _alarm ? CupertinoIcons.alarm : CupertinoIcons.bell,
          subtitle: widget.step.title,
        ),
        const SizedBox(height: 18),
        // Big time in the middle, updates while the wheel turns.
        Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(
                scale: Tween(begin: 0.9, end: 1.0).animate(a),
                child: child,
              ),
            ),
            child: Text(
              stepTimeText(context, _time),
              key: ValueKey('${_time.hour}:${_time.minute}'),
              style: TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
                color: p.textPrimary,
              ),
            ),
          ),
        ),
        if (widget.everyDay)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '🔁 ${tr.stepDailyHint}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: p.textSecondary),
            ),
          ),
        const SizedBox(height: 8),
        Container(
          height: 170,
          decoration: BoxDecoration(
            color: p.chip,
            borderRadius: BorderRadius.circular(22),
          ),
          child: CupertinoTheme(
            data: CupertinoThemeData(
              brightness: Theme.of(context).brightness,
              textTheme: CupertinoTextThemeData(
                dateTimePickerTextStyle:
                    TextStyle(fontSize: 21, color: p.textPrimary),
              ),
            ),
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.time,
              initialDateTime: _time,
              use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
              onDateTimeChanged: (d) {
                HapticFeedback.selectionClick();
                setState(() => _time = d);
              },
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          tr.alertType,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _KindCard(
                icon: CupertinoIcons.bell_fill,
                label: tr.alertNotification,
                selected: !_alarm,
                onTap: () => setState(() => _alarm = false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KindCard(
                icon: CupertinoIcons.alarm_fill,
                label: tr.alertAlarm,
                selected: _alarm,
                onTap: () => setState(() => _alarm = true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(
            _alarm ? tr.alertAlarmHint : tr.alertNotificationHint,
            key: ValueKey(_alarm),
            style: TextStyle(fontSize: 12, color: p.textHint),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () =>
              Navigator.pop<StepReminder>(context, (time: _result(), alarm: _alarm)),
          style: FilledButton.styleFrom(
            backgroundColor: p.primary,
            foregroundColor: p.onPrimary,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: const StadiumBorder(),
          ),
          child: Text(
            tr.save,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ),
        if (hadTime)
          TextButton.icon(
            onPressed: () => Navigator.pop<StepReminder>(
                context, (time: null, alarm: false)),
            style: TextButton.styleFrom(
              foregroundColor: Colors.redAccent,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: const Icon(CupertinoIcons.bell_slash, size: 17),
            label: Text(tr.removeReminder,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }
}

/// Notification / Alarm choice: a soft card that fills when selected.
class _KindCard extends StatelessWidget {
  const _KindCard({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = selected ? p.onPrimary : p.textPrimary;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? p.primary : p.chip,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: selected ? 1.15 : 1,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              child: Icon(icon, size: 18, color: fg),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small pill on a step: 🔔 3:30 PM (or ⏰ for an alarm).
class StepTimeChip extends StatelessWidget {
  const StepTimeChip({
    super.key,
    required this.step,
    this.onTap,
    this.compact = false,
  });

  final Subtask step;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = step.time;
    final has = t != null;
    final child = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: EdgeInsets.symmetric(
        horizontal: has ? (compact ? 7 : 9) : 7,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: has
            ? (step.alarm
                ? const Color(0xFFFF8A65).withValues(alpha: 0.18)
                : p.primary.withValues(alpha: 0.08))
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            !has
                ? CupertinoIcons.clock
                : step.alarm
                    ? CupertinoIcons.alarm_fill
                    : CupertinoIcons.bell_fill,
            size: compact ? 11 : 14,
            color: has
                ? (step.alarm ? const Color(0xFFFF7043) : p.textPrimary)
                : p.textHint,
          ),
          if (has) ...[
            const SizedBox(width: 4),
            Text(
              stepTimeText(context, t),
              style: TextStyle(
                fontSize: compact ? 10.5 : 12,
                fontWeight: FontWeight.w700,
                color: step.isDone ? p.textHint : p.textPrimary,
                decoration: step.isDone ? TextDecoration.lineThrough : null,
              ),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(4), child: child),
    );
  }
}
