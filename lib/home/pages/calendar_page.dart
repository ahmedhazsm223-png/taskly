import 'package:to_do_task/core/holidays/holidays.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:to_do_task/home/widgets/task_more_sheet.dart';
import 'package:to_do_task/home/widgets/daily_done_sheet.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/layout/responsive.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/utils/keyboard.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';
import 'package:to_do_task/home/models/task_model.dart';
import 'package:to_do_task/home/widgets/app_snack_bar.dart';
import 'package:to_do_task/home/widgets/celebration_dialog.dart';
import 'package:to_do_task/home/widgets/circle_button.dart';
import 'package:to_do_task/home/widgets/day_timeline.dart';
import 'package:to_do_task/home/widgets/task_card.dart';
import 'package:to_do_task/home/widgets/task_editor_sheet.dart';

/// Animated calendar. Each day with tasks has a ring that fills as its tasks
/// get done; a black pill glides to the selected day; the month can fold
/// into a single week. Tap a day to see its tasks below. Swipe left/right
/// (or use the arrows) to change month (or week).
///
/// A task belongs to its due date, or to the day it was created when it has
/// no due date.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  static Route<void> route(AddTaskCubit cubit) => MaterialPageRoute(
        settings: const RouteSettings(name: 'calendar'),
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: const CalendarPage(),
        ),
      );

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late DateTime _selected = _today();
  late DateTime _month = DateTime(_selected.year, _selected.month);

  /// Show the day as a timeline (true) or as a list of cards.
  bool _timeline = false;

  /// +1 when moving to a later month, -1 for an earlier one (slide direction).
  int _direction = 0;

  AddTaskCubit get cubit => context.read<AddTaskCubit>();

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  void _changeMonth(int delta) {
    setState(() {
      _direction = delta;
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  void _select(DateTime day) {
    setState(() {
      // Slide direction for the animations: later day → from the right.
      if (!AddTaskCubit.sameDay(day, _selected)) {
        _direction = day.isAfter(_selected) ? 1 : -1;
      }
      _selected = day;
      if (day.year != _month.year || day.month != _month.month) {
        _month = DateTime(day.year, day.month);
      }
    });
  }

  // ── Task actions (same as the home screen) ─────────────────
  Future<void> _add() async {
    hideKeyboard();
    final now = DateTime.now();
    // Today: one hour from now (rounded). Other days: 9:00 AM.
    final due = AddTaskCubit.sameDay(_selected, now)
        ? DateTime(now.year, now.month, now.day, now.hour + 1)
        : DateTime(_selected.year, _selected.month, _selected.day, 9);
    final draft = await showTaskEditor(context, initialDue: due);
    hideKeyboard();
    if (draft == null) return;
    cubit.addTask(
      draft.title,
      categoryId: draft.categoryId,
      dueDate: draft.dueDate,
      repeatMinutes: draft.repeatMinutes,
      everyDay: draft.everyDay,
      notes: draft.notes,
      subtasks: draft.subtasks,
      alarm: draft.alarm,
      voice: draft.voice,
      attachments: draft.attachments,
      action: draft.action,
      priority: draft.priority,
      weekdays: draft.weekdays,
      monthDay: draft.monthDay,
      remindBefore: draft.remindBefore,
    );
    // Jump to the day the task was saved on.
    _select(AddTaskCubit.dayOf(cubit.tasks.last));
  }

  Future<void> _edit(Task task) async {
    hideKeyboard();
    final draft = await showTaskEditor(context, task: task);
    hideKeyboard();
    if (draft == null) return;
    cubit.updateTask(
      task.id,
      title: draft.title,
      categoryId: draft.categoryId,
      dueDate: draft.dueDate,
      repeatMinutes: draft.repeatMinutes,
      everyDay: draft.everyDay,
      notes: draft.notes,
      subtasks: draft.subtasks,
      alarm: draft.alarm,
      voice: draft.voice,
      attachments: draft.attachments,
      action: draft.action,
      priority: draft.priority,
      weekdays: draft.weekdays,
      monthDay: draft.monthDay,
      remindBefore: draft.remindBefore,
    );
  }

  void _delete(Task task) {
    final removed = cubit.removeTask(task.id);
    if (removed == null) return;
    showAppSnackBar(
      context,
      context.tr.taskDeleted,
      actionLabel: context.tr.undo,
      onAction: () => cubit.restore([removed]),
    );
  }

  // ── Week / month mode ──────────────────────────────────────
  /// false = show the whole month, true = show only the selected week.
  bool _weekMode = false;

  void _toggleWeekMode() {
    HapticFeedback.selectionClick();
    setState(() => _weekMode = !_weekMode);
  }

  /// Arrows and swipes: one month, or one week in week mode.
  void _step(int delta) {
    HapticFeedback.selectionClick();
    if (_weekMode) {
      _select(_selected.add(Duration(days: 7 * delta)));
    } else {
      _changeMonth(delta);
    }
  }

  // ── UI ─────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return BlocConsumer<AddTaskCubit, AddTaskState>(
      listenWhen: (_, s) => s is AddTaskAllDone,
      listener: (context, _) => showCelebration(context),
      builder: (context, _) {
        final dayTasks = cubit.tasksOn(_selected);
        return Scaffold(
          body: SafeArea(
            child: MaxWidthBox(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    sliver: SliverList.list(
                      children: [
                        Row(
                          children: [
                            CircleButton(
                              icon: rtl
                                  ? CupertinoIcons.chevron_right
                                  : CupertinoIcons.chevron_left,
                              onTap: () => Navigator.pop(context),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                tr.calendar,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            _TodayPill(
                              label: tr.today,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                _select(_today());
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        _CalendarCard(
                          month: _month,
                          selected: _selected,
                          direction: _direction,
                          weekMode: _weekMode,
                          tasksOn: cubit.tasksOn,
                          monthTasks: _monthTasks(),
                          onSelect: (d) {
                            HapticFeedback.selectionClick();
                            _select(d);
                          },
                          onStep: _step,
                          onToggleWeekMode: _toggleWeekMode,
                        ),
                        const SizedBox(height: 24),
                        _DayTitle(day: _selected, count: dayTasks.length),
                        const SizedBox(height: 12),
                        for (final h in Holidays.instance.on(_selected))
                          _HolidayCard(key: ValueKey(h.key), holiday: h),
                        if (dayTasks.isNotEmpty) ...[
                          _ViewToggle(
                            timeline: _timeline,
                            onChanged: (v) {
                              HapticFeedback.selectionClick();
                              setState(() => _timeline = v);
                            },
                          ),
                          const SizedBox(height: 16),
                        ],
                      ],
                    ),
                  ),
                  if (dayTasks.isEmpty)
                    SliverToBoxAdapter(child: _NoTasks(text: tr.noTasksThisDay))
                  else if (_timeline)
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverToBoxAdapter(
                        child: DayTimeline(
                          key: ValueKey(_selected),
                          day: _selected,
                          tasks: dayTasks,
                          onOpen: _edit,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverList.builder(
                        itemCount: dayTasks.length,
                        itemBuilder: (_, i) {
                          final t = dayTasks[i];
                          return _Appear(
                            key: ValueKey('${_selected}_${t.id}'),
                            index: i,
                            child: TaskCard(
                              key: ValueKey(t.id),
                              task: t,
                              colorPickerOpen: cubit.colorPickerTaskId == t.id,
                              onToggle: (v) {
                                // A daily task on another day is only a
                                // view: ticking it would tick today.
                                if (t.everyDay &&
                                    !AddTaskCubit.sameDay(
                                        _selected, DateTime.now())) {
                                  HapticFeedback.lightImpact();
                                  showAppSnackBar(
                                      context, context.tr.dailyTickToday);
                                  return;
                                }
                                checkTask(context, cubit, t, v);
                              },
                              onEdit: () => _edit(t),
                              onDelete: () => _delete(t),
                              onColorButton: () =>
                                  cubit.toggleColorPicker(t.id),
                              onColorPicked: (c) => cubit.changeColor(t.id, c),
                              onSubtaskToggle: (id) =>
                                  cubit.toggleSubtask(t.id, id),
                              onPin: () => cubit.togglePin(t.id),
                              onMore: () =>
                                  showTaskMoreSheet(context, cubit, t),
                            ),
                          );
                        },
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 110)),
                ],
              ),
            ),
          ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerFloat,
          floatingActionButton:
              _AddButton(label: tr.addForThisDay, onTap: _add),
        );
      },
    );
  }

  /// Tasks of the shown month (a daily task counts once).
  List<Task> _monthTasks() => cubit.tasks.where((t) {
        if (t.everyDay) return true;
        final d = AddTaskCubit.dayOf(t);
        return d.year == _month.year && d.month == _month.month;
      }).toList();
}

// ── Calendar card ────────────────────────────────────────────
class _CalendarCard extends StatelessWidget {
  const _CalendarCard({
    required this.month,
    required this.selected,
    required this.direction,
    required this.weekMode,
    required this.tasksOn,
    required this.monthTasks,
    required this.onSelect,
    required this.onStep,
    required this.onToggleWeekMode,
  });

  final DateTime month;
  final DateTime selected;
  final int direction;
  final bool weekMode;
  final List<Task> Function(DateTime day) tasksOn;
  final List<Task> monthTasks;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onStep;
  final VoidCallback onToggleWeekMode;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final locale = Localizations.localeOf(context).languageCode;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final firstWeekday =
        MaterialLocalizations.of(context).firstDayOfWeekIndex; // 0 = Sunday

    // Weekday names in the right order for this language.
    final names = DateFormat.E(locale).dateSymbols.NARROWWEEKDAYS;
    final weekdayLabels = [
      for (var i = 0; i < 7; i++) names[(firstWeekday + i) % 7],
    ];

    // The weeks to draw: the whole month, or only the selected week.
    final rows = weekMode
        ? [_weekOf(selected, firstWeekday)]
        : _monthWeeks(month, firstWeekday);
    final gridKey = weekMode ? 'w${rows.first.first}' : 'm$month';

    final done = monthTasks.where((t) => t.isDone).length;
    final ratio = monthTasks.isEmpty ? 0.0 : done / monthTasks.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(28),
        boxShadow: p.shadow,
      ),
      child: Column(
        children: [
          // Month name + arrows.
          Row(
            children: [
              Expanded(
                child: ClipRect(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 380),
                    switchInCurve: Curves.easeOutBack,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, anim) {
                      final incoming = child.key == ValueKey(month);
                      final dy = (incoming ? 1.0 : -1.0) *
                          (direction == 0 ? 0.0 : direction.toDouble());
                      return FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween(
                            begin: Offset(0, 0.6 * dy),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      );
                    },
                    layoutBuilder: (current, previous) => Stack(
                      alignment: AlignmentDirectional.centerStart,
                      children: [...previous, if (current != null) current],
                    ),
                    child: Text.rich(
                      key: ValueKey(month),
                      TextSpan(children: [
                        TextSpan(
                          text: DateFormat.MMMM(locale).format(month),
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                            letterSpacing: -0.3,
                          ),
                        ),
                        TextSpan(
                          text: '  ${DateFormat.y(locale).format(month)}',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w300,
                            color: p.textHint,
                          ),
                        ),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              CircleButton(
                icon: rtl
                    ? CupertinoIcons.chevron_right
                    : CupertinoIcons.chevron_left,
                size: 38,
                flat: true,
                onTap: () => onStep(-1),
              ),
              const SizedBox(width: 8),
              CircleButton(
                icon: rtl
                    ? CupertinoIcons.chevron_left
                    : CupertinoIcons.chevron_right,
                size: 38,
                flat: true,
                onTap: () => onStep(1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Month progress: "12 tasks · 8 done" + a bar that grows.
          Row(
            children: [
              // Shrinks (with "…") on small phones with big text.
              Flexible(
                child: Text(
                  tr.monthSummary(monthTasks.length, done),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: ratio),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, __) => ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: v,
                      minHeight: 5,
                      backgroundColor: p.chip,
                      valueColor: AlwaysStoppedAnimation(p.primary),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final w in weekdayLabels)
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.textHint,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          // Swipe to change month (or week). The grid slides in from the
          // swipe side and its height animates between month and week.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() < 200) return;
              final next = v < 0 ? 1 : -1; // swipe left = next
              onStep(rtl ? -next : next);
            },
            child: AnimatedSize(
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 340),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) {
                    final incoming = child.key == ValueKey(gridKey);
                    final dx = (incoming ? 1.0 : -1.0) *
                        direction.toDouble() *
                        (rtl ? -1 : 1);
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween(
                          begin: Offset(dx * 0.3, 0),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    );
                  },
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, if (current != null) current],
                  ),
                  child: _DaysGrid(
                    key: ValueKey(gridKey),
                    rows: rows,
                    month: month,
                    weekMode: weekMode,
                    selected: selected,
                    tasksOn: tasksOn,
                    onSelect: onSelect,
                  ),
                ),
              ),
            ),
          ),
          // Handle: switch between month and week.
          Tooltip(
            message: weekMode ? tr.showMonth : tr.showWeek,
            child: InkWell(
              onTap: onToggleWeekMode,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
                child: AnimatedRotation(
                  turns: weekMode ? 0.5 : 0,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    CupertinoIcons.chevron_up,
                    size: 18,
                    color: p.textHint,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The 7 days of the week that contains [day].
  static List<DateTime> _weekOf(DateTime day, int firstWeekday) {
    final back = (day.weekday % 7 - firstWeekday + 7) % 7;
    final start = DateTime(day.year, day.month, day.day - back);
    return [
      for (var i = 0; i < 7; i++)
        DateTime(start.year, start.month, start.day + i),
    ];
  }

  /// All weeks that show [month] (with a few days of the months around it).
  static List<List<DateTime>> _monthWeeks(DateTime month, int firstWeekday) {
    final first = DateTime(month.year, month.month);
    final last = DateTime(month.year, month.month + 1, 0);
    final weeks = <List<DateTime>>[];
    var week = _weekOf(first, firstWeekday);
    while (!week.first.isAfter(last)) {
      weeks.add(week);
      final next = week.last;
      week = _weekOf(
        DateTime(next.year, next.month, next.day + 1),
        firstWeekday,
      );
    }
    return weeks;
  }
}

/// The day cells, plus the black "selected" pill that glides between them.
class _DaysGrid extends StatelessWidget {
  const _DaysGrid({
    super.key,
    required this.rows,
    required this.month,
    required this.weekMode,
    required this.selected,
    required this.tasksOn,
    required this.onSelect,
  });

  final List<List<DateTime>> rows;
  final DateTime month;
  final bool weekMode;
  final DateTime selected;
  final List<Task> Function(DateTime day) tasksOn;
  final ValueChanged<DateTime> onSelect;

  static const double cellHeight = 54;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final today = DateTime.now();

    // Where is the selected day?
    int? selRow, selCol;
    for (var r = 0; r < rows.length; r++) {
      final c = rows[r].indexWhere((d) => AddTaskCubit.sameDay(d, selected));
      if (c != -1) {
        selRow = r;
        selCol = c;
        break;
      }
    }

    return LayoutBuilder(builder: (context, box) {
      final cellWidth = box.maxWidth / 7;
      final pill = (cellWidth - 4).clamp(30.0, 48.0);
      return SizedBox(
        height: rows.length * cellHeight,
        child: Stack(
          children: [
            // The selection pill slides (with a little bounce) to the
            // tapped day.
            if (selRow != null)
              AnimatedPositionedDirectional(
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutBack,
                start: selCol! * cellWidth + (cellWidth - pill) / 2,
                top: selRow * cellHeight + (cellHeight - 48) / 2,
                width: pill,
                height: 48,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.primary,
                    borderRadius: BorderRadius.circular(17),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                ),
              ),
            Column(
              children: [
                for (var r = 0; r < rows.length; r++)
                  Row(
                    children: [
                      for (var c = 0; c < 7; c++)
                        Expanded(
                          child: _WaveIn(
                            // Cells pop in one after another, like a wave.
                            delay: (r + c) * 22,
                            child: _DayCell(
                              day: rows[r][c],
                              inMonth:
                                  weekMode || rows[r][c].month == month.month,
                              isSelected: r == selRow && c == selCol,
                              isToday: AddTaskCubit.sameDay(rows[r][c], today),
                              tasks: tasksOn(rows[r][c]),
                              onTap: () => onSelect(rows[r][c]),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      );
    });
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.isSelected,
    required this.isToday,
    required this.tasks,
    required this.onTap,
  });

  final DateTime day;
  final bool inMonth;
  final bool isSelected;
  final bool isToday;
  final List<Task> tasks;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final total = tasks.length;
    final done = tasks.where((t) => t.isDone).length;
    final progress = total == 0 ? 0.0 : done / total;

    final color = isSelected
        ? p.onPrimary
        : inMonth
            ? p.textPrimary
            : p.textHint.withValues(alpha: 0.6);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: _DaysGrid.cellHeight,
        child: Center(
          child: SizedBox(
            width: 38,
            height: 38,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // Progress ring: fills as the day's tasks get done.
                if (total > 0)
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => CustomPaint(
                      size: const Size.square(38),
                      painter: _RingPainter(
                        progress: v,
                        track: isSelected
                            ? p.onPrimary.withValues(alpha: 0.25)
                            : p.chip,
                        fill: isSelected ? p.onPrimary : p.primary,
                      ),
                    ),
                  ),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 250),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: isSelected || isToday
                        ? FontWeight.w800
                        : FontWeight.w500,
                    color: color,
                  ),
                  child: Text('${day.day}'),
                ),
                // Eid, Ramadan, White Days…: a tiny picture in the corner.
                if (Holidays.instance.on(day) case [final h, ...])
                  PositionedDirectional(
                    top: -3,
                    end: -5,
                    child: Opacity(
                      opacity: inMonth ? 1 : 0.4,
                      child: Text(h.emoji,
                          style: const TextStyle(fontSize: 10, height: 1)),
                    ),
                  ),
                // Today: a small pulsing dot.
                if (isToday)
                  Positioned(
                    bottom: 1,
                    child:
                        _PulseDot(color: isSelected ? p.onPrimary : p.danger),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ring around a day: gray track + black arc for the done part.
class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.track,
    required this.fill,
  });

  final double progress;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 2.6;
    final rect = Offset.zero & size;
    final circle = rect.deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(circle, 0, 6.2832, false, paint..color = track);
    if (progress > 0) {
      canvas.drawArc(
        circle,
        -1.5708, // start at the top
        6.2832 * progress,
        false,
        paint..color = fill,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.track != track || old.fill != fill;
}

/// Pops a child in after [delay] ms (scale + fade), used for the day wave.
class _WaveIn extends StatefulWidget {
  const _WaveIn({required this.delay, required this.child});

  final int delay;
  final Widget child;

  @override
  State<_WaveIn> createState() => _WaveInState();
}

class _WaveInState extends State<_WaveIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  late final Animation<double> _scale =
      CurvedAnimation(parent: _c, curve: Curves.easeOutBack);

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Opacity(
        opacity: _c.value,
        child: Transform.scale(scale: 0.5 + 0.5 * _scale.value, child: child),
      ),
      child: widget.child,
    );
  }
}

/// A small dot that softly grows and fades, forever.
class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});

  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(count: 4); // a few pulses, then rest (saves battery)

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 12,
      height: 12,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Stack(
          alignment: Alignment.center,
          children: [
            // Glow that grows and fades.
            Container(
              width: 4 + 8 * _c.value,
              height: 4 + 8 * _c.value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withValues(alpha: 0.35 * (1 - _c.value)),
              ),
            ),
            Container(
              width: 4,
              height: 4,
              decoration:
                  BoxDecoration(shape: BoxShape.circle, color: widget.color),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Small parts ──────────────────────────────────────────────
/// Selected day: big number + weekday and month. Slides when it changes.
class _DayTitle extends StatelessWidget {
  const _DayTitle({required this.day, required this.count});

  final DateTime day;
  final int count;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final locale = Localizations.localeOf(context).languageCode;
    final isToday = AddTaskCubit.sameDay(day, DateTime.now());
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.25), end: Offset.zero)
              .animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
          child: child,
        ),
      ),
      child: Row(
        key: ValueKey('$day$count'),
        children: [
          Text(
            '${day.day}',
            style: TextStyle(
              fontSize: 40,
              height: 1,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isToday ? tr.today : DateFormat.EEEE(locale).format(day),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  '${DateFormat.yMMMM(locale).format(day)}  ·  '
                  '${Holidays.instance.hijriLabel(day, ar: tr.isAr)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: p.textSecondary),
                ),
              ],
            ),
          ),
          if (count > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: p.primary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                tr.tasksCount(count),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.onPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// No tasks on the selected day: a calendar icon that floats up and down.
class _NoTasks extends StatefulWidget {
  const _NoTasks({required this.text});

  final String text;

  @override
  State<_NoTasks> createState() => _NoTasksState();
}

class _NoTasksState extends State<_NoTasks>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat(reverse: true, count: 4);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (_, child) => Transform.translate(
              offset: Offset(0, -6 * Curves.easeInOut.transform(_c.value)),
              child: child,
            ),
            child: Container(
              width: 96,
              height: 96,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surface,
                shape: BoxShape.circle,
                boxShadow: p.shadow,
              ),
              child: Image.asset('assets/emoji/e_sleep.png'),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            widget.text,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textSecondary, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _TodayPill extends StatelessWidget {
  const _TodayPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surface,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: p.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        color: p.primary,
        shape: const StadiumBorder(),
        elevation: 6,
        shadowColor: Colors.black38,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.add, color: p.onPrimary, size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.onPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades and slides a task card in, one after another.
class _Appear extends StatelessWidget {
  const _Appear({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 300 + 60 * index.clamp(0, 6)),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: c),
      ),
      child: child,
    );
  }
}

/// "List | Timeline" switch with a sliding white pill.
class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.timeline, required this.onChanged});

  final bool timeline;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    Widget part(String text, IconData icon, bool value) => Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(value),
            child: SizedBox(
              height: 40,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon,
                      size: 16,
                      color: timeline == value ? p.onPrimary : p.textSecondary),
                  const SizedBox(width: 6),
                  Text(
                    text,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: timeline == value ? p.onPrimary : p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: timeline
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              child: Container(
                height: 40,
                decoration: BoxDecoration(
                  color: p.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          Row(
            children: [
              part(tr.list, CupertinoIcons.list_bullet, false),
              part(tr.timeline, CupertinoIcons.time, true),
            ],
          ),
        ],
      ),
    );
  }
}

/// Eid, Ramadan, White Days… on the selected day.
class _HolidayCard extends StatelessWidget {
  const _HolidayCard({super.key, required this.holiday});

  final Holiday holiday;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ar = context.tr.isAr;
    final note = holiday.note(ar);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      builder: (_, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.9 + 0.1 * t, child: child),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFFFFC857).withValues(alpha: 0.22),
              const Color(0xFF6FA8F5).withValues(alpha: 0.16),
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(holiday.emoji, style: const TextStyle(fontSize: 22)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    holiday.name(ar),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  if (note.isNotEmpty)
                    Text(
                      note,
                      style: TextStyle(fontSize: 12, color: p.textSecondary),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
