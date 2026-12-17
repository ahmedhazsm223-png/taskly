import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/launcher/app_launcher.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/home/models/task_category.dart';
import 'package:to_do_task/home/models/task_model.dart';

import 'task_card.dart' show formatDue;
import 'attachments.dart';
import 'priority.dart';
import 'step_reminder_sheet.dart';
import 'task_action.dart';
import 'voice_note.dart';

/// What the editor returns when the user taps Save.
typedef TaskDraft = ({
  String title,
  String? categoryId,
  DateTime? dueDate,
  int? repeatMinutes,
  bool everyDay,
  String notes,
  List<Subtask> subtasks,
  bool alarm,
  VoiceNote? voice,
  List<Attachment> attachments,
  TaskAction? action,
  TaskPriority priority,
  List<int> weekdays,
  int? monthDay,
  int remindBefore,
});

/// Bottom sheet to create a task ([task] == null) or edit one.
Future<TaskDraft?> showTaskEditor(
  BuildContext context, {
  Task? task,
  String initialTitle = '',
  DateTime? initialDue,
}) {
  return showAppSheet<TaskDraft>(
    context,
    builder: (_) => _TaskEditorSheet(
      task: task,
      initialTitle: initialTitle,
      initialDue: initialDue,
    ),
  );
}

class _TaskEditorSheet extends StatefulWidget {
  const _TaskEditorSheet({
    this.task,
    required this.initialTitle,
    this.initialDue,
  });

  final Task? task;
  final String initialTitle;

  /// Pre-filled due date for a new task (e.g. the day picked in the calendar).
  final DateTime? initialDue;

  @override
  State<_TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<_TaskEditorSheet> {
  late final TextEditingController _title =
      TextEditingController(text: widget.task?.title ?? widget.initialTitle);
  late String? _categoryId = widget.task?.categoryId;
  late DateTime? _dueDate = widget.task?.dueDate ?? widget.initialDue;
  late int? _repeat = widget.task?.repeatMinutes;
  late bool _everyDay = widget.task?.everyDay ?? false;

  /// 0 once, 1 daily, 2 weekly, 3 monthly.
  late int _repeatKind = widget.task == null || !widget.task!.everyDay
      ? 0
      : widget.task!.monthDay != null
          ? 3
          : widget.task!.weekdays.isNotEmpty
              ? 2
              : 1;
  late List<int> _weekdays = [...?widget.task?.weekdays];
  late int _remindBefore = widget.task?.remindBefore ?? 0;

  int get _monthDayValue =>
      widget.task?.monthDay ?? (_dueDate ?? DateTime.now()).day;

  void _setRepeatKind(int k) {
    HapticFeedback.selectionClick();
    setState(() {
      _repeatKind = k;
      _everyDay = k != 0;
      if (k == 2 && _weekdays.isEmpty) {
        _weekdays = [(_dueDate ?? DateTime.now()).weekday];
      }
    });
  }

  /// A good "remind me" time for the due date: soon → on time,
  /// later today → 10 min before, another day → 1 hour before.
  int get _suggestedBefore {
    final due = _dueDate;
    if (due == null) return 0;
    final left = due.difference(DateTime.now());
    if (left < const Duration(hours: 2)) return 0;
    if (left < const Duration(hours: 24)) return 10;
    return 60;
  }
  late bool _alarm = widget.task?.alarm ?? false;
  late VoiceNote? _voice = widget.task?.voice;
  late final List<Attachment> _attachments = [...?widget.task?.attachments];
  late TaskAction? _action = widget.task?.action;
  late TaskPriority _priority = widget.task?.priority ?? TaskPriority.none;

  Future<void> _pickAction() async {
    FocusScope.of(context).unfocus(); // no keyboard popping up after
    AppLauncher.instance.apps(); // start loading the app list now
    final r = await showActionPicker(context, current: _action);
    if (r != null && mounted) setState(() => _action = r.action);
  }

  /// "Quick action": the button it will show, or an "Add" box.
  Widget _actionField(AppPalette p, AppStrings tr) {
    final a = _action;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: a != null
          ? Align(
              key: ValueKey(a),
              alignment: AlignmentDirectional.centerStart,
              child:
                  TaskActionButton(action: a, big: false, onEdit: _pickAction),
            )
          : Material(
              key: const ValueKey('none'),
              color: p.chip,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _pickAction,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.bolt,
                          size: 18, color: p.textSecondary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(tr.addQuickAction,
                            style: TextStyle(color: p.textHint, fontSize: 14)),
                      ),
                      Icon(CupertinoIcons.chevron_forward,
                          size: 16, color: p.textHint),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  /// Files recorded in this sheet. The ones not saved are deleted on close.
  final List<String> _newFiles = [];
  bool _saved = false;
  late final TextEditingController _notes =
      TextEditingController(text: widget.task?.notes ?? '');
  late final List<Subtask> _subtasks = [...?widget.task?.subtasks];
  final TextEditingController _step = TextEditingController();
  final FocusNode _stepFocus = FocusNode();

  void _addStep() {
    final text = _step.text.trim();
    if (text.isEmpty) return;
    setState(() => _subtasks.add(Subtask.create(text)));
    _step.clear();
    _stepFocus.requestFocus(); // keep typing the next step
  }

  /// Pick (or change, or remove) a step's reminder time.
  /// Pick (or change, or remove) a step's quick action.
  Future<void> _stepAction(Subtask st) async {
    FocusScope.of(context).unfocus();
    AppLauncher.instance.apps();
    final r = await showActionPicker(context, current: st.action);
    if (r == null || !mounted) return;
    setState(() {
      final i = _subtasks.indexWhere((x) => x.id == st.id);
      if (i != -1) _subtasks[i] = st.copyWith(action: () => r.action);
    });
  }

  Future<void> _stepReminder(Subtask st) async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final r = await showStepReminder(
      context,
      step: st,
      day: !_everyDay && _dueDate != null ? _dueDate! : now,
      everyDay: _everyDay,
    );
    if (r == null || !mounted) return;
    setState(() {
      final i = _subtasks.indexWhere((x) => x.id == st.id);
      if (i == -1) return;
      _subtasks[i] = st.copyWith(time: () => r.time, alarm: r.alarm);
    });
  }

  /// Choices for "repeat today" (minutes). null = off.
  static const List<int?> _repeatOptions = [null, 30, 60, 120, 180, 240];

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
  }

  static void _deleteFile(String path) {
    File(path).delete().catchError((_) => File(path));
  }

  @override
  void dispose() {
    for (final f in _newFiles) {
      final kept = f == _voice?.path || _attachments.any((a) => a.path == f);
      if (!_saved || !kept) _deleteFile(f);
    }
    _title.dispose();
    _notes.dispose();
    _step.dispose();
    _stepFocus.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final start = _dueDate ?? now.add(const Duration(hours: 1));
    // iPhone: the iOS date + time wheel in one sheet.
    final platform = Theme.of(context).platform;
    if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
      return _pickDateIos(start.isBefore(now) ? now : start, now);
    }
    final date = await showDatePicker(
      context: context,
      initialDate: start.isBefore(now) ? now : start,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(start),
    );
    if (time == null) return;
    setState(() {
      _dueDate =
          DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _pickDateIos(DateTime start, DateTime now) async {
    final p = context.palette;
    final tr = context.tr;
    var chosen = start;
    final ok = await showAppSheet<bool>(
      context,
      builder: (ctx) => SheetSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(title: tr.dueDate, icon: CupertinoIcons.calendar),
            SizedBox(
              height: 220,
              child: CupertinoTheme(
                data: CupertinoThemeData(
                  brightness: Theme.of(context).brightness,
                ),
                child: CupertinoDatePicker(
                  initialDateTime: start,
                  minimumDate: DateTime(now.year, now.month, now.day),
                  maximumDate: now.add(const Duration(days: 365 * 3)),
                  use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
                  onDateTimeChanged: (d) => chosen = d,
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: p.primary,
                foregroundColor: p.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: const StadiumBorder(),
              ),
              child: Text(
                tr.save,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) setState(() => _dueDate = chosen);
  }

  Future<void> _newCategory() async {
    final c = await showAppSheet<TaskCategory>(
      context,
      builder: (_) => const _NewCategorySheet(),
    );
    if (c != null && mounted) setState(() => _categoryId = c.id);
  }

  Future<void> _deleteCategory(TaskCategory c) async {
    final tr = context.tr;
    final ok = await showAdaptiveDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog.adaptive(
        title: Text(tr.deleteCategory),
        content: Text(tr.deleteCategoryBody),
        actions: [
          adaptiveAction(ctx, tr.cancel, () => Navigator.pop(ctx, false)),
          adaptiveAction(ctx, tr.delete, () => Navigator.pop(ctx, true),
              destructive: true),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    TaskCategory.remove(c.id);
    setState(() {
      if (_categoryId == c.id) _categoryId = null;
    });
  }

  void _save() {
    if (_title.text.trim().isEmpty) return;
    _saved = true;
    // The old recording was removed or replaced: delete its file.
    final old = widget.task?.voice?.path;
    if (old != null && old != _voice?.path) _deleteFile(old);
    // Attachments removed in this sheet: delete their copies.
    for (final a in widget.task?.attachments ?? const <Attachment>[]) {
      if (!_attachments.contains(a)) _deleteFile(a.path);
    }
    Navigator.pop<TaskDraft>(context, (
      title: _title.text.trim(),
      categoryId: _categoryId,
      dueDate: _dueDate,
      repeatMinutes: _dueDate == null ? null : _repeat,
      everyDay: _everyDay,
      notes: _notes.text.trim(),
      // A step typed but not added yet is kept too.
      subtasks: [
        // Steps with a time move with the task's day.
        for (final st in _subtasks)
          _dueDate != null && !_everyDay ? st.onDay(_dueDate!) : st,
        if (_step.text.trim().isNotEmpty) Subtask.create(_step.text.trim()),
      ],
      alarm: _dueDate != null && _alarm,
      voice: _voice,
      attachments: _attachments,
      action: _action,
      priority: _priority,
      weekdays: _repeatKind == 2 ? ([..._weekdays]..sort()) : const <int>[],
      monthDay: _repeatKind == 3 ? _monthDayValue : null,
      remindBefore: _dueDate == null ? 0 : _remindBefore,
    ));
  }

  /// Steps already added (tap the circle to tick, × to remove), then a
  /// field to add one more.
  Widget _checklistEditor(AppPalette p, AppStrings tr) {
    return Container(
      decoration: BoxDecoration(
        color: p.chip,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final st in _subtasks)
              Padding(
                key: ValueKey(st.id),
                padding: const EdgeInsetsDirectional.only(start: 4, end: 4),
                child: Row(
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() {
                        final i = _subtasks.indexOf(st);
                        _subtasks[i] = st.copyWith(isDone: !st.isDone);
                      }),
                      icon: Icon(
                        st.isDone
                            ? CupertinoIcons.check_mark_circled_solid
                            : CupertinoIcons.circle,
                        size: 20,
                        color: st.isDone ? p.textPrimary : p.textHint,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        st.title,
                        style: TextStyle(
                          color: st.isDone ? p.textSecondary : p.textPrimary,
                          decoration:
                              st.isDone ? TextDecoration.lineThrough : null,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    StepTimeChip(step: st, onTap: () => _stepReminder(st)),
                    StepActionIcon(
                      action: st.action,
                      onTap: () => _stepAction(st),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _subtasks.remove(st)),
                      icon: Icon(CupertinoIcons.xmark,
                          size: 15, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                const SizedBox(width: 16),
                Icon(CupertinoIcons.plus, size: 18, color: p.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _step,
                    focusNode: _stepFocus,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _addStep(),
                    style: TextStyle(color: p.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: tr.addStep,
                      hintStyle: TextStyle(color: p.textHint),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                ListenableBuilder(
                  listenable: _step,
                  builder: (_, __) => AnimatedOpacity(
                    duration: const Duration(milliseconds: 150),
                    opacity: _step.text.trim().isEmpty ? 0 : 1,
                    child: IconButton(
                      onPressed: _addStep,
                      icon: Icon(CupertinoIcons.arrow_up_circle_fill,
                          color: p.textPrimary),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final canSave = _title.text.trim().isNotEmpty;

    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 10),
          child: Text(
            text,
            style: TextStyle(
              color: p.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        );

    return SheetSurface(
      // Save stays above the keyboard, always in reach.
      footer: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: canSave ? _save : null,
              style: FilledButton.styleFrom(
                backgroundColor: p.primary,
                foregroundColor: p.onPrimary,
                disabledBackgroundColor: p.chip,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: const StadiumBorder(),
              ),
              child: Text(
                tr.save,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ),
          ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetHeader(
            title: widget.task == null ? tr.newTask : tr.editTask,
            icon: widget.task == null
                ? CupertinoIcons.plus
                : CupertinoIcons.pencil,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            minLines: 1,
            maxLines: 4,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            autofocus: widget.task == null && widget.initialTitle.isEmpty,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            style: TextStyle(color: p.textPrimary, fontSize: 16),
            decoration: InputDecoration(
              hintText: tr.titleHint,
              hintStyle: TextStyle(color: p.textHint),
              filled: true,
              fillColor: p.chip,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          label(tr.details),
          TextField(
            controller: _notes,
            minLines: 2,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(color: p.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: tr.notesHint,
              hintStyle: TextStyle(color: p.textHint),
              prefixIcon: Padding(
                padding: const EdgeInsets.only(bottom: 22),
                child: Icon(CupertinoIcons.text_alignleft,
                    size: 18, color: p.textSecondary),
              ),
              filled: true,
              fillColor: p.chip,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          label(tr.attachments),
          AttachmentsField(
            items: _attachments,
            onChanged: () => setState(() {}),
            onCopied: _newFiles.add,
          ),
          label(tr.voiceNote),
          VoiceNoteField(
            value: _voice,
            onChanged: (v) => setState(() => _voice = v),
            onRecorded: _newFiles.add,
          ),
          label(_subtasks.isEmpty
              ? tr.checklist
              : '${tr.checklist} · ${tr.steps(_subtasks.where((x) => x.isDone).length, _subtasks.length)}'),
          _checklistEditor(p, tr),
          label(tr.quickAction),
          _actionField(p, tr),
          label(tr.priority),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final pr in TaskPriority.values)
                _ChoicePill(
                  label: priorityName(tr, pr),
                  icon: pr == TaskPriority.none
                      ? CupertinoIcons.flag
                      : CupertinoIcons.flag_fill,
                  iconColor: priorityColor(pr),
                  selected: _priority == pr,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _priority = pr);
                  },
                ),
            ],
          ),
          label(tr.category),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ChoicePill(
                label: tr.none,
                selected: _categoryId == null,
                onTap: () => setState(() => _categoryId = null),
              ),
              for (final c in TaskCategory.all)
                _ChoicePill(
                  label: tr.categoryName(c.id),
                  icon: c.icon,
                  iconColor: c.color,
                  selected: _categoryId == c.id,
                  onTap: () => setState(() => _categoryId = c.id),
                  // Your own categories: long-press to delete.
                  onLongPress: c.isCustom ? () => _deleteCategory(c) : null,
                ),
              _ChoicePill(
                label: tr.newCategory,
                icon: CupertinoIcons.add,
                selected: false,
                dashed: true,
                onTap: _newCategory,
              ),
            ],
          ),
          label(tr.repeatTask),
          Row(
            children: [
              for (final (k, name, icon) in [
                (0, tr.once, CupertinoIcons.circle),
                (1, tr.repeatDaily, CupertinoIcons.arrow_2_circlepath),
                (2, tr.repeatWeekly, CupertinoIcons.calendar_today),
                (3, tr.repeatMonthly, CupertinoIcons.calendar),
              ]) ...[
                if (k > 0) const SizedBox(width: 6),
                Expanded(
                  child: _RepeatTile(
                    label: name,
                    icon: icon,
                    selected: _repeatKind == k,
                    onTap: () => _setRepeatKind(k),
                  ),
                ),
              ],
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: switch (_repeatKind) {
              2 => Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _WeekdayPicker(
                    selected: _weekdays,
                    onChanged: (d) => setState(() => _weekdays = d),
                  ),
                ),
              3 => Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    tr.monthlyOn(_monthDayValue),
                    style: TextStyle(color: p.textSecondary, fontSize: 12),
                  ),
                ),
              1 => Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _dueDate == null ? tr.everyDayNeedsTime : tr.everyDayHint,
                    style: TextStyle(color: p.textSecondary, fontSize: 12),
                  ),
                ),
              _ => const SizedBox(width: double.infinity),
            },
          ),
          label(tr.dueDate),
          Row(
            children: [
              Expanded(
                child: _ChoicePill(
                  label: _dueDate == null
                      ? tr.pickDate
                      : formatDue(context, _dueDate!),
                  icon: CupertinoIcons.calendar,
                  selected: _dueDate != null,
                  onTap: _pickDate,
                  large: true,
                ),
              ),
              if (_dueDate != null) ...[
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: () => setState(() => _dueDate = null),
                  icon: const Icon(CupertinoIcons.xmark, size: 18),
                ),
              ],
            ],
          ),
          if (_dueDate != null) ...[
            label(tr.remindMe),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (m, name) in [
                  (0, tr.atTime),
                  (10, tr.before10m),
                  (60, tr.before1h),
                  (1440, tr.before1d),
                ])
                  _ChoicePill(
                    // ✨ marks the time we suggest for this due date.
                    label: m == _suggestedBefore ? '$name ✨' : name,
                    icon: m == 0 ? CupertinoIcons.bell : CupertinoIcons.timer,
                    selected: _remindBefore == m,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _remindBefore = m);
                    },
                  ),
              ],
            ),
            // Several reminders in one day: only for once / daily tasks.
            if (_repeatKind < 2) ...[
            label(tr.repeatToday),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in _repeatOptions)
                  _ChoicePill(
                    label: m == null ? tr.off : tr.interval(m),
                    icon: m == null ? null : CupertinoIcons.repeat,
                    selected: _repeat == m,
                    onTap: () => setState(() => _repeat = m),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Builder(builder: (context) {
              final times = Task.reminderTimesFor(
                  _dueDate!.subtract(Duration(minutes: _remindBefore)),
                  _repeat);
              final fmt = DateFormat.jm(
                Localizations.localeOf(context).languageCode,
              );
              return Text(
                tr.remindersToday(
                  times.length,
                  fmt.format(times.first),
                  fmt.format(times.last),
                ),
                style: TextStyle(color: p.textSecondary, fontSize: 12),
              );
            }),
            ],
            label(tr.alertType),
            Row(
              children: [
                Expanded(
                  child: _ChoicePill(
                    label: tr.alertNotification,
                    icon: CupertinoIcons.bell,
                    selected: !_alarm,
                    onTap: () => setState(() => _alarm = false),
                    large: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ChoicePill(
                    label: tr.alertAlarm,
                    icon: CupertinoIcons.alarm,
                    selected: _alarm,
                    onTap: () => setState(() => _alarm = true),
                    large: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                _alarm ? tr.alertAlarmHint : tr.alertNotificationHint,
                key: ValueKey(_alarm),
                style: TextStyle(color: p.textSecondary, fontSize: 12),
              ),
            ),
          ],
          if ((widget.task?.log ?? const []).isNotEmpty) ...[
            label(tr.history),
            _HistoryTimeline(events: widget.task!.log),
          ],
        ],
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
    this.large = false,
    this.onLongPress,
    this.dashed = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final IconData? icon;
  final Color? iconColor;
  final bool large;

  /// Outlined (the "New category" pill).
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = selected ? p.onPrimary : p.textPrimary;
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(
          horizontal: 14,
          vertical: large ? 14 : 9,
        ),
        decoration: BoxDecoration(
          color: selected
              ? p.primary
              : dashed
                  ? Colors.transparent
                  : p.chip,
          borderRadius: BorderRadius.circular(20),
          border: dashed ? Border.all(color: p.border, width: 1.4) : null,
        ),
        child: Row(
          mainAxisSize: large ? MainAxisSize.max : MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: selected ? fg : (iconColor ?? fg)),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "New category": name, icon and color, with a live preview pill.
class _NewCategorySheet extends StatefulWidget {
  const _NewCategorySheet();

  @override
  State<_NewCategorySheet> createState() => _NewCategorySheetState();
}

class _NewCategorySheetState extends State<_NewCategorySheet> {
  final _name = TextEditingController();
  int _icon = 0;
  int _color = 0;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _create() {
    if (_name.text.trim().isEmpty) return;
    Navigator.pop(context, TaskCategory.add(_name.text, _icon, _color));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final color = TaskCategory.colors[_color];
    final ready = _name.text.trim().isNotEmpty;

    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 10),
          child: Text(
            t,
            style: TextStyle(
              color: p.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        );

    return SheetSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: tr.newCategory, icon: CupertinoIcons.tag),
          const SizedBox(height: 18),
          // Preview: how the new category will look.
          Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    TaskCategory.imageOf(_icon),
                    width: 24,
                    height: 24,
                    cacheWidth: 72,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    ready ? _name.text.trim() : tr.newCategory,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: ready ? p.textPrimary : p.textHint,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: 20,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _create(),
            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              counterText: '',
              hintText: tr.categoryNameHint,
              hintStyle: TextStyle(color: p.textHint),
              filled: true,
              fillColor: p.chip,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          label(tr.icon),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < TaskCategory.icons.length; i++)
                GestureDetector(
                  onTap: () => setState(() => _icon = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color:
                          i == _icon ? color.withValues(alpha: 0.22) : p.chip,
                      shape: BoxShape.circle,
                      border: i == _icon
                          ? Border.all(color: color, width: 2)
                          : null,
                    ),
                    padding: const EdgeInsets.all(8),
                    child: Image.asset(
                      TaskCategory.imageOf(i),
                      cacheWidth: 96,
                    ),
                  ),
                ),
            ],
          ),
          label(tr.color),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < TaskCategory.colors.length; i++)
                GestureDetector(
                  onTap: () => setState(() => _color = i),
                  child: AnimatedScale(
                    scale: i == _color ? 1.12 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: TaskCategory.colors[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color:
                              i == _color ? p.textPrimary : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: i == _color
                          ? const Icon(Icons.check_rounded,
                              size: 18, color: Colors.white)
                          : null,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: ready ? _create : null,
            style: FilledButton.styleFrom(
              backgroundColor: p.primary,
              foregroundColor: p.onPrimary,
              disabledBackgroundColor: p.chip,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: const StadiumBorder(),
            ),
            child: Text(
              tr.create,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}

/// Once / Daily / Weekly / Monthly: a small card with an icon.
class _RepeatTile extends StatelessWidget {
  const _RepeatTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = selected ? p.onPrimary : p.textPrimary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? p.primary : p.chip,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            AnimatedScale(
              scale: selected ? 1.15 : 1,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutBack,
              child: Icon(icon, size: 18, color: fg),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Seven round day buttons (M T W T F S S). At least one stays on.
class _WeekdayPicker extends StatelessWidget {
  const _WeekdayPicker({required this.selected, required this.onChanged});

  final List<int> selected;
  final ValueChanged<List<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final lang = Localizations.localeOf(context).languageCode;
    // Start the week on Saturday in Arabic, Monday in English.
    final order = tr.isAr ? [6, 7, 1, 2, 3, 4, 5] : [1, 2, 3, 4, 5, 6, 7];
    // 2024-01-01 was a Monday.
    String name(int wd) => DateFormat(tr.isAr ? 'EEEE' : 'EEEEE', lang)
        .format(DateTime(2024, 1, wd))
        .characters
        .take(tr.isAr ? 1 : 2)
        .toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr.pickDays,
            style: TextStyle(color: p.textSecondary, fontSize: 12)),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final wd in order)
              Builder(builder: (context) {
                final on = selected.contains(wd);
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    if (on && selected.length == 1) return;
                    onChanged(on
                        ? (selected.where((d) => d != wd).toList())
                        : [...selected, wd]);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    width: on ? 40 : 36,
                    height: on ? 40 : 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? p.primary : p.chip,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      name(wd),
                      style: TextStyle(
                        color: on ? p.onPrimary : p.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ],
    );
  }
}

/// The task's history: dots on a line, newest first.
class _HistoryTimeline extends StatelessWidget {
  const _HistoryTimeline({required this.events});

  final List<TaskEvent> events;

  static IconData _icon(TaskEventKind k) => switch (k) {
        TaskEventKind.created => CupertinoIcons.sparkles,
        TaskEventKind.edited => CupertinoIcons.pencil,
        TaskEventKind.postponed => CupertinoIcons.clock,
        TaskEventKind.completed => CupertinoIcons.checkmark_alt,
        TaskEventKind.reopened => CupertinoIcons.arrow_uturn_left,
        TaskEventKind.archived => CupertinoIcons.archivebox,
        TaskEventKind.restored => CupertinoIcons.arrow_counterclockwise,
        TaskEventKind.focused => CupertinoIcons.timer,
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final lang = Localizations.localeOf(context).languageCode;
    final fmt = DateFormat('d MMM · ', lang).add_jm();
    final list = events.reversed.take(12).toList();
    return Column(
      children: [
        for (final (i, e) in list.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 30,
                  child: Column(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: e.kind == TaskEventKind.completed
                              ? const Color(0xFF34C759)
                              : p.chip,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _icon(e.kind),
                          size: 14,
                          color: e.kind == TaskEventKind.completed
                              ? Colors.white
                              : p.textPrimary,
                        ),
                      ),
                      if (i < list.length - 1)
                        Expanded(
                          child: Container(width: 2, color: p.border),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 5, bottom: 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr.eventName(e.kind.name),
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Text(
                          fmt.format(e.at),
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
