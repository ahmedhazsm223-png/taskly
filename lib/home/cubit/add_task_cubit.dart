import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:to_do_task/core/cache/cache_helper.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/home_widget/app_home_widget.dart';
import 'package:to_do_task/core/home_widget/home_widget_service.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/notifications/app_local_notifications.dart';
import 'package:to_do_task/core/notifications/local_notification_service.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/home/models/task_model.dart';

part 'add_task_state.dart';

enum TaskFilter { all, active, done }

/// Order of the home list. [manual] = your own order (drag to move).
enum TaskSort { manual, time, priority, newest }

/// A removed task and where it was, so it can be put back (undo).
typedef RemovedTask = ({int index, Task task});

class AddTaskCubit extends Cubit<AddTaskState> {
  AddTaskCubit({
    CacheHelper? cache,
    LocalNotificationService? notifications,
    HomeWidgetService? homeWidget,
  })  : _cache = cache ?? SharedPrefHelper.instance,
        _notifications = notifications ?? AppLocalNotifications.instance,
        _homeWidget = homeWidget ?? AppHomeWidget.instance,
        super(AddTaskInitial());

  static const String _tasksKey = 'tasks_v2';
  static const String _legacyKey = 'todolist';
  static const String _historyKey = 'completion_history';
  static const String _remindersKey = 'reminders_on';
  static const String _sortKey = 'task_sort';
  static const String _archiveKey = 'archive_v1';
  static const String _trashKey = 'trash_v1';
  static const String _goalKey = 'daily_goal';
  static const String _focusKey = 'focus_log_v1';

  /// Deleted tasks stay in "Recently deleted" this long.
  static const Duration trashKeep = Duration(days: 30);

  /// Settings switch: false = no notifications or alarms at all.
  bool get remindersOn => _cache.getBool(_remindersKey) ?? true;

  Future<void> setRemindersOn(bool on) async {
    await _cache.setBool(_remindersKey, on);
    emit(AddTaskSuccess());
    // Cancel everything, or schedule again what is still needed.
    await Future.wait([for (final t in tasks) _syncReminder(t)]);
  }

  final CacheHelper _cache;
  final LocalNotificationService _notifications;
  final HomeWidgetService _homeWidget;

  /// App text in the current language (used by the home screen widget).
  /// The home page sets it; changing the language refreshes the widget.
  AppStrings get strings => _strings;
  AppStrings _strings = const AppStrings(false);
  set strings(AppStrings value) {
    if (value.isAr == _strings.isAr) return;
    _strings = value;
    refreshHomeWidget();
  }

  /// Text used in reminder notifications ("Reminder" / "تذكير").
  String reminderLabel = 'Reminder';

  List<Task> tasks = [];

  /// Hidden old tasks (not deleted). Newest first.
  List<Task> archived = [];

  /// Deleted tasks, kept [trashKeep] so they can be restored. Newest first.
  List<({Task task, DateTime at})> trash = [];

  /// Completed-task count per day, e.g. {"2026-12-13": 4}. Used for stats.
  Map<String, int> history = {};

  // ── Filters ────────────────────────────────────────────────
  TaskFilter filter = TaskFilter.all;
  String? categoryFilter;
  String query = '';

  /// Task whose color row is open.
  String? colorPickerTaskId;

  final List<Color> taskColors = AppPalette.taskAccents;

  /// How the list is ordered (saved, so it stays after a restart).
  late TaskSort sort = TaskSort.values.firstWhere(
    (s) => s.name == _cache.getString(_sortKey),
    orElse: () => TaskSort.manual,
  );

  void setSort(TaskSort s) {
    sort = s;
    _cache.setString(_sortKey, s.name);
    emit(AddTaskSuccess());
  }

  /// Pinned first, then by [sort]. Ties keep your own order.
  List<Task> _ordered(List<Task> list) {
    int bySort(Task a, Task b) {
      switch (sort) {
        case TaskSort.manual:
          return 0;
        case TaskSort.time:
          // Earliest due first; tasks without a time go last.
          if (a.dueDate == null || b.dueDate == null) {
            return (a.dueDate == null ? 1 : 0) - (b.dueDate == null ? 1 : 0);
          }
          return a.dueDate!.compareTo(b.dueDate!);
        case TaskSort.priority:
          return b.priority.index - a.priority.index;
        case TaskSort.newest:
          return b.createdAt.compareTo(a.createdAt);
      }
    }

    final order = {for (var i = 0; i < tasks.length; i++) tasks[i].id: i};
    return list
      ..sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        final c = bySort(a, b);
        return c != 0 ? c : order[a.id]!.compareTo(order[b.id]!);
      });
  }

  List<Task> get visibleTasks => _ordered(tasks.where((t) {
        if (filter == TaskFilter.active && t.isDone) return false;
        if (filter == TaskFilter.done && !t.isDone) return false;
        if (categoryFilter != null && t.categoryId != categoryFilter) {
          return false;
        }
        if (query.isNotEmpty &&
            !t.title.toLowerCase().contains(query.toLowerCase())) {
          return false;
        }
        return true;
      }).toList());

  /// Drag-to-reorder only makes sense on the full, unfiltered list in your
  /// own order.
  bool get canReorder =>
      sort == TaskSort.manual &&
      filter == TaskFilter.all &&
      categoryFilter == null &&
      query.isEmpty;

  /// Pins a task to the top, or unpins it.
  void togglePin(String id) =>
      _replace(id, (t) => t.copyWith(pinned: !t.pinned));

  int get doneCount => tasks.where((t) => t.isDone).length;

  // ── By day (calendar + home screen widget) ─────────────────
  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// The day a task belongs to in the calendar: its due date, or the day it
  /// was created when it has no due date.
  static DateTime dayOf(Task t) {
    final d = t.dueDate ?? t.createdAt;
    return DateTime(d.year, d.month, d.day);
  }

  /// Tasks that belong to [day], timed ones first.
  List<Task> tasksOn(DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final list = tasks.where((t) {
      if (t.everyDay) {
        // Repeating tasks show on each of their days from the day they
        // were made.
        final start =
            DateTime(t.createdAt.year, t.createdAt.month, t.createdAt.day);
        return !day.isBefore(start) && t.occursOn(day);
      }
      return sameDay(dayOf(t), day);
    })
        // "Done for today" ticks only today: other days show their own state.
        .map((t) => t.everyDay && !sameDay(day, today) ? t.viewOn(day) : t)
        .toList();
    list.sort((a, b) {
      if (a.dueDate == null || b.dueDate == null) {
        return (a.dueDate == null ? 1 : 0) - (b.dueDate == null ? 1 : 0);
      }
      return a.dueDate!.compareTo(b.dueDate!);
    });
    return list;
  }

  /// Open tasks for today: overdue and due today (by time), then tasks
  /// without a date. Tasks planned for later days are left out.
  List<Task> get todayTasks {
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day + 1);
    final timed = tasks
        .where((t) =>
            !t.isDone && t.dueDate != null && t.dueDate!.isBefore(endOfToday))
        .toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    final today = DateTime(now.year, now.month, now.day);
    final undated = tasks.where((t) =>
        !t.isDone && t.dueDate == null && (!t.everyDay || t.occursOn(today)));
    return [...timed, ...undated];
  }

  /// Sends today's tasks to the home screen widget.
  /// Never throws: a widget problem must not break the app.
  Future<void> refreshHomeWidget() async {
    try {
      await _homeWidget.show(_homeWidgetData());
    } catch (e) {
      debugPrint('Home widget: $e');
    }
  }

  /// Open tasks of the next 7 days (not today), soonest first. Daily
  /// tasks are left out: they are already in today's list.
  List<Task> get upcomingTasks {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final end = tomorrow.add(const Duration(days: 7));
    return tasks
        .where((t) =>
            !t.isDone &&
            (!t.everyDay || t.isWeekly || t.isMonthly) &&
            t.dueDate != null &&
            !t.dueDate!.isBefore(tomorrow) &&
            t.dueDate!.isBefore(end))
        .toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
  }

  HomeWidgetData _homeWidgetData() {
    final list = todayTasks;
    final tr = _strings;
    final lang = tr.isAr ? 'ar' : 'en';
    final time = DateFormat.jm(lang);
    final today = DateTime.now();
    String timeText(DateTime d) => sameDay(d, today)
        ? time.format(d)
        : DateFormat.MMMd(lang).format(d);
    // "Tomorrow · 3:00 PM", "Mon 21 · 9:00 AM".
    String laterText(DateTime d) {
      final tomorrow = today.add(const Duration(days: 1));
      final day = sameDay(d, tomorrow)
          ? tr.widgetTomorrow
          : DateFormat('EEE d', lang).format(d);
      return '$day · ${time.format(d)}';
    }

    // Today's progress: done today vs. still left (the list above, which
    // also has late tasks), so "1 left" and "0 of 1 done" always match.
    final doneToday = tasksOn(DateTime(today.year, today.month, today.day))
        .where((t) => t.isDone)
        .length;
    final total = doneToday + list.length;
    final later = upcomingTasks;

    return HomeWidgetData(
      date: DateFormat('EEEE, d MMM', lang).format(today),
      progress: total == 0 ? 0 : doneToday / total,
      progressText: total == 0 ? '' : tr.widgetProgress(doneToday, total),
      upcomingTitle: tr.widgetUpcoming,
      upcoming: [
        for (final t in later.take(HomeWidgetData.maxRows))
          HomeWidgetRow(id: t.id, title: t.title, time: laterText(t.dueDate!)),
      ],
      title: tr.widgetTitle,
      subtitle: list.isEmpty ? '' : tr.widgetLeft(list.length),
      emptyText: tr.widgetAllDone,
      moreText: list.length > HomeWidgetData.maxRows
          ? tr.widgetMore(list.length - HomeWidgetData.maxRows)
          : '',
      rows: [
        for (final t in list)
          HomeWidgetRow(
            id: t.id,
            title: t.title,
            time: t.dueDate == null ? '' : timeText(t.dueDate!),
            isLate: t.dueDate != null && t.dueDate!.isBefore(today),
          ),
      ],
    );
  }

  bool get allDone => tasks.isNotEmpty && doneCount == tasks.length;

  // ── Load / save ────────────────────────────────────────────
  void loadTasks() {
    final raw = _cache.getString(_tasksKey);
    if (raw != null) {
      tasks = (jsonDecode(raw) as List)
          .map((e) => Task.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      tasks = _migrateLegacy();
      if (tasks.isNotEmpty) _save();
    }
    final h = _cache.getString(_historyKey);
    if (h != null) {
      history = (jsonDecode(h) as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, v as int));
    }
    _loadBins();
    emit(AddTaskSuccess());
    startNewDay();
  }

  void _loadBins() {
    List<dynamic> read(String key) {
      try {
        return jsonDecode(_cache.getString(key) ?? '[]') as List;
      } catch (_) {
        return const [];
      }
    }

    archived = [
      for (final e in read(_archiveKey))
        if (e is Map<String, dynamic>) Task.fromJson(e),
    ];
    final now = DateTime.now();
    trash = [
      for (final e in read(_trashKey))
        if (e is Map<String, dynamic> && e['task'] is Map<String, dynamic>)
          (
            task: Task.fromJson(e['task'] as Map<String, dynamic>),
            at: DateTime.tryParse('${e['at']}') ?? now,
          ),
    ];
    // Older than 30 days: gone for good (with its photos and files).
    final old = trash.where((e) => now.difference(e.at) > trashKeep).toList();
    if (old.isNotEmpty) {
      for (final e in old) {
        _deleteTaskFiles(e.task);
      }
      trash.removeWhere(old.contains);
      _saveBins();
    }
  }

  Future<void> _saveBins() => Future.wait([
        _cache.setString(
            _archiveKey, jsonEncode(archived.map((t) => t.toJson()).toList())),
        _cache.setString(
          _trashKey,
          jsonEncode([
            for (final e in trash)
              {'task': e.task.toJson(), 'at': e.at.toIso8601String()},
          ]),
        ),
      ]);

  /// Deletes a task's voice note and attachment copies from the phone.
  static void _deleteTaskFiles(Task t) {
    for (final path in [
      if (t.voice != null) t.voice!.path,
      for (final a in t.attachments) a.path,
    ]) {
      File(path).delete().catchError((_) => File(path));
    }
  }

  /// Converts the old "title|done|day|date|color" format.
  List<Task> _migrateLegacy() {
    final old = _cache.getStringList(_legacyKey);
    if (old == null) return [];
    final result = <Task>[];
    for (var i = 0; i < old.length; i++) {
      final parts = old[i].split('|');
      if (parts.length < 4) continue;
      final created = _tryParseDate(parts[3]) ?? DateTime.now();
      result.add(Task(
        id: '${created.microsecondsSinceEpoch}$i',
        title: parts[0],
        isDone: parts[1] == 'true',
        createdAt: created,
        colorIndex: parts.length > 4 ? int.tryParse(parts[4]) ?? 0 : 0,
      ));
    }
    _cache.remove(_legacyKey);
    return result;
  }

  static DateTime? _tryParseDate(String s) {
    try {
      return DateFormat('dd/MM/yyyy').parse(s);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save() async {
    await _cache.setString(
      _tasksKey,
      jsonEncode(tasks.map((t) => t.toJson()).toList()),
    );
    await refreshHomeWidget();
  }

  Future<void> _saveHistory() =>
      _cache.setString(_historyKey, jsonEncode(history));

  /// Waits until the tasks are saved and the widget is updated
  /// (used by the background code before it stops).
  Future<void> flush() => Future.wait([_save(), _saveBins()]);

  void _changed() {
    emit(AddTaskSuccess());
    _save();
  }

  // ── Reminders ──────────────────────────────────────────────
  /// Cancels all of a task's reminders, then schedules the ones still needed.
  Future<void> _syncReminder(Task t) async {
    await _cancelReminders(t);
    if (!remindersOn) return;
    await Future.wait([_scheduleTask(t), _scheduleSteps(t)]);
  }

  /// Each checklist step with a time gets its own reminder.
  Future<void> _scheduleSteps(Task t) async {
    final now = DateTime.now();
    for (final st in t.subtasks) {
      final time = st.time;
      if (time == null) continue;
      DateTime at;
      if (t.everyDay) {
        // Daily task: rings every day. Done today → starts tomorrow.
        final day = (st.isDone || t.isDone)
            ? now.add(const Duration(days: 1))
            : now;
        at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
      } else {
        if (st.isDone || t.isDone || !time.isAfter(now)) continue;
        at = time;
      }
      await _notifications.schedule(
        id: t.stepNotificationId(st),
        title: '${st.alarm ? '⏰' : '🔔'} ${st.title}',
        body: t.title,
        dateTime: at,
        everyDay: t.everyDay,
        alarm: st.alarm,
        payload: t.stepPayload(st),
        openLabel: st.action == null
            ? null
            : _strings.actionTitle(st.action!.kind, st.action!.label),
      );
    }
  }

  Future<void> _scheduleTask(Task t) async {
    if (t.dueDate == null) return;

    final now = DateTime.now();
    final before = Duration(minutes: t.remindBefore);
    final openLabel = t.action == null
        ? null
        : _strings.actionTitle(t.action!.kind, t.action!.label);
    // "Gym" or "Gym · in 1 hour".
    final body = t.remindBefore > 0
        ? '${t.title} · ${_strings.remindIn(t.remindBefore)}'
        : t.title;
    final due = t.dueDate!;
    DateTime at(DateTime day) =>
        DateTime(day.year, day.month, day.day, due.hour, due.minute)
            .subtract(before);

    if (t.isWeekly || t.isMonthly) {
      // Repeats every week (one reminder per weekday) or every month.
      // Done today → from the next time it happens.
      final from = t.isDone ? now.add(const Duration(days: 1)) : now;
      final days = t.isMonthly ? [t.nextDay(from)] : _nextWeekdays(t, from);
      for (var k = 0; k < days.length; k++) {
        var first = at(days[k]);
        if (!first.isAfter(now)) {
          // Today's time already passed: the next week / month.
          first = at(t.nextDay(days[k].add(const Duration(days: 1))));
          if (t.isWeekly) first = at(days[k].add(const Duration(days: 7)));
        }
        await _notifications.schedule(
          id: t.notificationId(k),
          title: '⏰ $reminderLabel',
          body: body,
          dateTime: first,
          repeat: t.isMonthly ? ReminderRepeat.monthly : ReminderRepeat.weekly,
          alarm: t.alarm,
          payload: t.id,
          openLabel: openLabel,
        );
      }
      return;
    }

    var start = due.subtract(before);
    if (t.everyDay) {
      // Daily task: rings every day. If it's already done today, the
      // reminders start again tomorrow.
      final day = t.isDone ? now.add(const Duration(days: 1)) : now;
      start = at(day);
    } else if (t.isDone) {
      return;
    }

    final times = Task.reminderTimesFor(start, t.repeatMinutes);
    for (var k = 0; k < times.length; k++) {
      await _notifications.schedule(
        id: t.notificationId(k),
        title: '⏰ $reminderLabel',
        body: times.length > 1 ? '$body (${k + 1}/${times.length})' : body,
        dateTime: times[k],
        everyDay: t.everyDay,
        alarm: t.alarm,
        payload: t.id,
        openLabel: openLabel,
      );
    }

    // Still not done an hour after it was due: one "Overdue" nudge.
    if (!t.everyDay) {
      await _notifications.schedule(
        id: t.overdueNotificationId,
        title: '⚠️ ${_strings.overdueTitle}',
        body: t.title,
        dateTime: due.add(const Duration(hours: 1)),
        payload: t.id,
        openLabel: openLabel,
      );
    }
  }

  /// The next date of each weekday of a weekly task, from [from].
  static List<DateTime> _nextWeekdays(Task t, DateTime from) {
    final start = DateTime(from.year, from.month, from.day);
    return [
      for (final wd in [...t.weekdays]..sort())
        start.add(Duration(days: (wd - start.weekday) % 7)),
    ];
  }

  // ── Import (backup restore) ────────────────────────────────
  /// Adds tasks from a backup. Tasks already here (same id) are kept as
  /// they are. Returns how many were added.
  Future<int> importData({
    required List<Task> tasks,
    List<Task> archived = const [],
    List<({Task task, DateTime at})> trash = const [],
    Map<String, int> history = const {},
    String? focusJson,
  }) async {
    final have = {
      ...this.tasks.map((t) => t.id),
      ...this.archived.map((t) => t.id),
      ...this.trash.map((e) => e.task.id),
    };
    final add = tasks.where((t) => !have.contains(t.id)).toList();
    this.tasks.addAll(add);
    this.archived.addAll(archived.where((t) => !have.contains(t.id)));
    this.trash.addAll(trash.where((e) => !have.contains(e.task.id)));
    // Stats: keep the bigger number of each day.
    for (final e in history.entries) {
      if (e.value > (this.history[e.key] ?? 0)) this.history[e.key] = e.value;
    }
    if (focusJson != null && (_cache.getString(_focusKey) ?? '[]') == '[]') {
      await _cache.setString(_focusKey, focusJson);
    }
    for (final t in add) {
      _syncReminder(t);
    }
    emit(AddTaskSuccess());
    await Future.wait([_save(), _saveBins(), _saveHistory()]);
    return add.length;
  }

  // ── Daily goal ─────────────────────────────────────────────
  /// How many tasks to finish each day (0 = no goal).
  int get dailyGoal => _cache.getInt(_goalKey) ?? 0;

  Future<void> setDailyGoal(int n) async {
    AppFirebase.instance.log('daily_goal_set', {'goal': n});
    await _cache.setInt(_goalKey, n.clamp(0, 50));
    emit(AddTaskSuccess());
  }

  /// Tasks finished today (from the stats history).
  int get doneToday => history[dayKey(DateTime.now())] ?? 0;

  // ── Focus sessions ─────────────────────────────────────────
  /// Finished focus sessions: when, how long, and for which task.
  List<({DateTime at, int minutes, String? taskId})> get focusLog {
    try {
      final raw = jsonDecode(_cache.getString(_focusKey) ?? '[]') as List;
      return [
        for (final e in raw)
          if (e is Map && DateTime.tryParse('${e['at']}') != null)
            (
              at: DateTime.parse('${e['at']}'),
              minutes: (e['m'] as num?)?.toInt() ?? 0,
              taskId: e['t'] as String?,
            ),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Saves a finished focus session (keeps the last 500).
  Future<void> addFocusSession(int minutes, {String? taskId}) async {
    AppFirebase.instance.log('focus_done', {'minutes': minutes});
    final log = [
      ...focusLog,
      (at: DateTime.now(), minutes: minutes, taskId: taskId),
    ];
    final keep = log.length > 500 ? log.sublist(log.length - 500) : log;
    await _cache.setString(
      _focusKey,
      jsonEncode([
        for (final e in keep)
          {
            'at': e.at.toIso8601String(),
            'm': e.minutes,
            if (e.taskId != null) 't': e.taskId,
          },
      ]),
    );
    if (taskId != null) {
      final i = tasks.indexWhere((t) => t.id == taskId);
      if (i != -1) {
        tasks[i] = tasks[i].logged(TaskEventKind.focused);
        await _save();
      }
    }
    emit(AddTaskSuccess());
  }

  /// Focus minutes and sessions on [day].
  ({int minutes, int sessions}) focusOn(DateTime day) {
    var m = 0, n = 0;
    for (final e in focusLog) {
      if (sameDay(e.at, day)) {
        m += e.minutes;
        n++;
      }
    }
    return (minutes: m, sessions: n);
  }

  // ── Daily review ───────────────────────────────────────────
  /// Finished today (repeating tasks included).
  List<Task> get finishedToday {
    final now = DateTime.now();
    return tasks
        .where((t) =>
            t.isDone && t.completedAt != null && sameDay(t.completedAt!, now))
        .toList()
      ..sort((a, b) => a.completedAt!.compareTo(b.completedAt!));
  }

  /// Not done, and their day has passed (not today).
  List<Task> get overdueTasks {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return tasks
        .where((t) =>
            !t.isDone && t.dueDate != null && t.dueDate!.isBefore(today))
        .toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
  }

  /// Not done, planned for today.
  List<Task> get openToday {
    final now = DateTime.now();
    return tasks
        .where((t) =>
            !t.isDone && t.dueDate != null && sameDay(t.dueDate!, now))
        .toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
  }

  /// Moves a task to tomorrow at the same time.
  void carryOver(String id) {
    final t = byId(id);
    if (t == null || t.dueDate == null) return;
    final now = DateTime.now();
    final d = t.dueDate!;
    postpone(id, DateTime(now.year, now.month, now.day + 1, d.hour, d.minute));
  }

  /// Moves every unfinished task of today and the past days to tomorrow
  /// (not repeating tasks: they come back by themselves). Returns how many.
  int carryOverAll() {
    final list = [...openToday, ...overdueTasks].where((t) => !t.everyDay);
    var n = 0;
    for (final t in list) {
      carryOver(t.id);
      n++;
    }
    return n;
  }

  // ── Snooze / postpone ──────────────────────────────────────
  /// "Snooze" on a notification: the same reminder again in [minutes].
  /// The task itself doesn't change.
  Future<void> snoozeReminder(String payload, {int minutes = 15}) async {
    AppFirebase.instance.log('reminder_snoozed', {'minutes': minutes});
    final found = fromPayload(payload);
    if (found == null) return;
    final t = found.task;
    final st = found.step;
    final alarm = st?.alarm ?? t.alarm;
    await _notifications.schedule(
      id: t.snoozeNotificationId,
      title: '💤 ${st?.title ?? reminderLabel}',
      body: st == null ? t.title : t.title,
      dateTime: DateTime.now().add(Duration(minutes: minutes)),
      alarm: alarm,
      payload: payload,
    );
  }

  /// Moves a task to a new time (15 min later, tomorrow…). Saved in its
  /// history as "postponed".
  void postpone(String id, DateTime to) {
    AppFirebase.instance.log('task_postponed');
    _replace(
      id,
      (t) => t
          .copyWith(
            dueDate: () => to,
            subtasks: [for (final st in t.subtasks) st.onDay(to)],
          )
          .logged(TaskEventKind.postponed),
    );
  }

  // ── Archive / recently deleted ─────────────────────────────
  /// Hides a task without deleting it. Its reminders stop.
  void archive(String id) {
    final i = tasks.indexWhere((t) => t.id == id);
    if (i == -1) return;
    final t = tasks.removeAt(i);
    AppFirebase.instance.log('task_archived');
    _cancelReminders(t);
    archived.insert(0, t.copyWith(pinned: false).logged(TaskEventKind.archived));
    _saveBins();
    _changed();
  }

  /// Back from the archive or from "Recently deleted" to the list.
  void unarchive(String id) {
    final i = archived.indexWhere((t) => t.id == id);
    if (i == -1) return;
    final t = archived.removeAt(i).logged(TaskEventKind.restored);
    tasks.add(t);
    _syncReminder(t);
    _saveBins();
    _changed();
  }

  void restoreFromTrash(String id) {
    final i = trash.indexWhere((e) => e.task.id == id);
    if (i == -1) return;
    final t = trash.removeAt(i).task.logged(TaskEventKind.restored);
    tasks.add(t);
    _syncReminder(t);
    _saveBins();
    _changed();
  }

  /// Deletes for good: from the archive or from "Recently deleted".
  void deleteForever(String id) {
    for (final e in trash.where((e) => e.task.id == id)) {
      _deleteTaskFiles(e.task);
    }
    for (final t in archived.where((t) => t.id == id)) {
      _deleteTaskFiles(t);
    }
    trash.removeWhere((e) => e.task.id == id);
    archived.removeWhere((t) => t.id == id);
    _saveBins();
    emit(AddTaskSuccess());
  }

  void emptyTrash() {
    for (final e in trash) {
      _deleteTaskFiles(e.task);
    }
    trash.clear();
    _saveBins();
    emit(AddTaskSuccess());
  }

  Future<void> _cancelReminders(Task t) => Future.wait([
        for (var k = 0; k < Task.maxReminders; k++)
          _notifications.cancel(t.notificationId(k)),
        _notifications.cancel(t.overdueNotificationId),
        _notifications.cancel(t.snoozeNotificationId),
        for (final st in t.subtasks)
          _notifications.cancel(t.stepNotificationId(st)),
      ]);

  // ── Add / edit ─────────────────────────────────────────────
  void addTask(
    String title, {
    String? categoryId,
    DateTime? dueDate,
    int? repeatMinutes,
    bool everyDay = false,
    String notes = '',
    List<Subtask> subtasks = const [],
    bool alarm = false,
    VoiceNote? voice,
    List<Attachment> attachments = const [],
    TaskAction? action,
    TaskPriority priority = TaskPriority.none,
    List<int> weekdays = const [],
    int? monthDay,
    int remindBefore = 0,
  }) {
    if (title.trim().isEmpty) return;
    final task = Task.create(
      title: title.trim(),
      categoryId: categoryId,
      dueDate: dueDate,
      repeatMinutes: dueDate == null ? null : repeatMinutes,
      everyDay: everyDay,
      notes: notes.trim(),
      subtasks: subtasks,
      alarm: alarm,
      voice: voice,
      attachments: attachments,
      action: action,
      priority: priority,
      weekdays: everyDay ? weekdays : const [],
      monthDay: everyDay ? monthDay : null,
      remindBefore: dueDate == null ? 0 : remindBefore,
    );
    tasks.add(task);
    AppFirebase.instance.log('task_added', {
      'repeat': !everyDay
          ? 'none'
          : monthDay != null
              ? 'monthly'
              : weekdays.isNotEmpty
                  ? 'weekly'
                  : 'daily',
      'alert': dueDate == null ? 'none' : (alarm ? 'alarm' : 'notification'),
      'has_time': dueDate == null ? 0 : 1,
      'steps': subtasks.length,
      'action': action?.kind.name ?? 'none',
      'has_voice': voice == null ? 0 : 1,
      'files': attachments.length,
      'priority': priority.name,
      'category': categoryId == null ? 0 : 1,
    });
    _syncReminder(task);
    _askAlarmPermission(task);
    _changed();
  }

  /// Alarms ring exactly on time only with the "Alarms & reminders"
  /// permission (Android 12+). Ask once, then schedule again.
  Future<void> _askAlarmPermission(Task t) async {
    final stepAlarm = t.subtasks.any((s) => s.alarm && s.time != null);
    if (!stepAlarm && (!t.alarm || t.dueDate == null)) return;
    if (await _notifications.requestAlarmPermission()) {
      final now = byId(t.id);
      if (now != null) await _syncReminder(now);
    }
  }

  void updateTask(
    String id, {
    required String title,
    String? categoryId,
    DateTime? dueDate,
    int? repeatMinutes,
    bool everyDay = false,
    String notes = '',
    List<Subtask> subtasks = const [],
    bool alarm = false,
    VoiceNote? voice,
    List<Attachment> attachments = const [],
    TaskAction? action,
    TaskPriority priority = TaskPriority.none,
    List<int> weekdays = const [],
    int? monthDay,
    int remindBefore = 0,
  }) {
    _replace(
      id,
      (t) => t.copyWith(
        title: title.trim(),
        categoryId: () => categoryId,
        dueDate: () => dueDate,
        repeatMinutes: () => dueDate == null ? null : repeatMinutes,
        everyDay: everyDay,
        notes: notes.trim(),
        subtasks: subtasks,
        alarm: alarm,
        voice: () => voice,
        attachments: attachments,
        action: () => action,
        priority: priority,
        weekdays: everyDay ? weekdays : const [],
        monthDay: () => everyDay ? monthDay : null,
        remindBefore: dueDate == null ? 0 : remindBefore,
      ).logged(TaskEventKind.edited),
    );
    final t = byId(id);
    if (t != null) _askAlarmPermission(t);
  }

  /// Silences a ringing reminder, but keeps the later ones (e.g. tomorrow's
  /// for a daily task).
  Future<void> stopAlarm(String taskId, int notificationId) async {
    await _notifications.cancel(notificationId);
    final t = byId(taskId);
    if (t != null) await _syncReminder(t);
  }

  // ── Checklist ──────────────────────────────────────────────
  /// Ticks / unticks one checklist item of a task.
  void toggleSubtask(String taskId, String subtaskId) {
    final i = tasks.indexWhere((t) => t.id == taskId);
    if (i == -1) return;
    final t = tasks[i];
    tasks[i] = t.copyWith(subtasks: [
      for (final st in t.subtasks)
        st.id == subtaskId ? st.copyWith(isDone: !st.isDone) : st,
    ]);
    _syncReminder(tasks[i]);
    _changed();
  }

  /// Ticks a step from its reminder (the "Done" button or the alarm
  /// screen). Waits until saved.
  Future<void> completeSubtask(String taskId, String subtaskId) async {
    final t = byId(taskId);
    if (t == null) return;
    final st = t.subtasks.where((x) => x.id == subtaskId).firstOrNull;
    if (st == null || st.isDone) return;
    toggleSubtask(taskId, subtaskId);
    await _save();
  }

  /// Finds a task (and maybe one of its steps) from a notification
  /// payload: "taskId" or "taskId#stepId".
  ({Task task, Subtask? step})? fromPayload(String? payload) {
    if (payload == null) return null;
    final parts = payload.split(Task.stepSeparator);
    final t = byId(parts.first);
    if (t == null) return null;
    if (parts.length < 2) return (task: t, step: null);
    final st = t.subtasks.where((x) => x.id == parts[1]).firstOrNull;
    return st == null ? null : (task: t, step: st);
  }

  // ── Daily tasks ────────────────────────────────────────────
  /// Starts a new day for daily tasks: finished yesterday → not done today,
  /// and their date moves to today. Call on app start and when the app
  /// comes back to the screen.
  void startNewDay() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var changed = false;
    for (var i = 0; i < tasks.length; i++) {
      final t = tasks[i];
      if (!t.everyDay) continue;
      // Next day it happens (today for a daily task).
      final rolled = t.rolledTo(t.nextDay(today));
      if (rolled.isDone != t.isDone ||
          rolled.dueDate != t.dueDate ||
          !listEquals(rolled.subtasks, t.subtasks)) {
        tasks[i] = rolled;
        _syncReminder(rolled);
        changed = true;
      }
    }
    if (changed) {
      _changed();
    } else {
      refreshHomeWidget();
    }
  }

  Task? byId(String id) {
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  void _replace(String id, Task Function(Task) change) {
    final i = tasks.indexWhere((t) => t.id == id);
    if (i == -1) return;
    // Steps removed in the editor: stop their reminders too.
    _cancelReminders(tasks[i]);
    tasks[i] = change(tasks[i]);
    _syncReminder(tasks[i]);
    _changed();
  }

  // ── Complete ───────────────────────────────────────────────
  /// Marks a task done from outside the app screen (the home screen
  /// widget, or the notification's "Done" button). Waits until saved.
  Future<void> completeTask(String id) async {
    final t = byId(id);
    if (t == null || t.isDone) return;
    await toggleDone(id, true);
  }

  Future<void> toggleDone(String id, bool value) async {
    final i = tasks.indexWhere((t) => t.id == id);
    if (i == -1) return;
    final old = tasks[i];
    final now = DateTime.now();

    if (value) {
      _bumpHistory(now, 1);
    } else if (old.completedAt != null) {
      _bumpHistory(old.completedAt!, -1);
    }

    AppFirebase.instance.log(
        value ? (old.everyDay ? 'task_done_today' : 'task_done') : 'task_reopened');
    tasks[i] = old
        .copyWith(isDone: value, completedAt: () => value ? now : null)
        .logged(value ? TaskEventKind.completed : TaskEventKind.reopened, now);
    // Celebrate only when this tap finished the last open task.
    emit(value && allDone ? AddTaskAllDone() : AddTaskSuccess());
    await Future.wait([_syncReminder(tasks[i]), _save(), _saveHistory()]);
  }

  /// A daily task the user doesn't need any more: done now, and it stops
  /// coming back every day (its reminders stop too).
  Future<void> finishForever(String id) async {
    final i = tasks.indexWhere((t) => t.id == id);
    if (i == -1) return;
    final old = tasks[i];
    if (!old.isDone) _bumpHistory(DateTime.now(), 1);
    AppFirebase.instance.log('task_finished_forever');
    await _cancelReminders(old);
    tasks[i] = (old.isDone ? old : old.logged(TaskEventKind.completed)).copyWith(
      everyDay: false,
      isDone: true,
      completedAt: () => old.completedAt ?? DateTime.now(),
      repeatMinutes: () => null,
    );
    emit(allDone ? AddTaskAllDone() : AddTaskSuccess());
    await Future.wait([_syncReminder(tasks[i]), _save(), _saveHistory()]);
  }

  void _bumpHistory(DateTime day, int by) {
    final key = dayKey(day);
    final next = (history[key] ?? 0) + by;
    if (next <= 0) {
      history.remove(key);
    } else {
      history[key] = next;
    }
  }

  static String dayKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  // ── Color ──────────────────────────────────────────────────
  void toggleColorPicker(String id) {
    colorPickerTaskId = colorPickerTaskId == id ? null : id;
    emit(AddTaskSuccess());
  }

  void changeColor(String id, int colorIndex) =>
      _replace(id, (t) => t.copyWith(colorIndex: colorIndex));

  // ── Delete + undo ──────────────────────────────────────────
  RemovedTask? removeTask(String id) {
    final i = tasks.indexWhere((t) => t.id == id);
    if (i == -1) return null;
    final task = tasks.removeAt(i);
    AppFirebase.instance.log('task_deleted');
    _cancelReminders(task);
    trash.insert(0, (task: task, at: DateTime.now()));
    _saveBins();
    _changed();
    return (index: i, task: task);
  }

  List<RemovedTask> clearCompleted() {
    final removed = <RemovedTask>[];
    for (var i = 0; i < tasks.length; i++) {
      if (tasks[i].isDone) {
        removed.add((index: i, task: tasks[i]));
        _cancelReminders(tasks[i]);
      }
    }
    tasks.removeWhere((t) => t.isDone);
    final now = DateTime.now();
    trash.insertAll(0, [for (final r in removed) (task: r.task, at: now)]);
    _saveBins();
    _changed();
    return removed;
  }

  /// Puts removed tasks back where they were.
  void restore(List<RemovedTask> removed) {
    final sorted = [...removed]..sort((a, b) => a.index.compareTo(b.index));
    for (final r in sorted) {
      tasks.insert(r.index.clamp(0, tasks.length), r.task);
      _syncReminder(r.task);
    }
    // Undo: not in "Recently deleted" any more.
    final ids = {for (final r in removed) r.task.id};
    trash.removeWhere((e) => ids.contains(e.task.id));
    _saveBins();
    _changed();
  }

  // ── Reorder ────────────────────────────────────────────────
  /// [oldIndex] / [newIndex] are places in the list you see (pinned
  /// first), which can differ from the saved order.
  void reorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    final list = visibleTasks;
    final t = list.removeAt(oldIndex);
    list.insert(newIndex, t);
    tasks = list;
    _changed();
  }

  // ── Filters ────────────────────────────────────────────────
  void setFilter(TaskFilter f) {
    filter = f;
    emit(AddTaskSuccess());
  }

  void setCategoryFilter(String? id) {
    categoryFilter = categoryFilter == id ? null : id;
    emit(AddTaskSuccess());
  }

  void setQuery(String q) {
    query = q.trim();
    emit(AddTaskSuccess());
  }

  // ── Stats ──────────────────────────────────────────────────
  int get currentStreak {
    var day = DateTime.now();
    // Today not done yet? The streak can still continue from yesterday.
    if ((history[dayKey(day)] ?? 0) == 0) {
      day = day.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while ((history[dayKey(day)] ?? 0) > 0) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  int get bestStreak {
    if (history.isEmpty) return 0;
    final days = history.keys.map(DateTime.parse).toList()..sort();
    var best = 1, run = 1;
    for (var i = 1; i < days.length; i++) {
      final gap = days[i].difference(days[i - 1]).inDays;
      run = gap == 1 ? run + 1 : 1;
      if (run > best) best = run;
    }
    return best;
  }

  /// Completed count for each of the last 7 days (oldest first).
  List<({DateTime day, int count})> get last7Days {
    final today = DateTime.now();
    return List.generate(7, (i) {
      final d = today.subtract(Duration(days: 6 - i));
      return (day: d, count: history[dayKey(d)] ?? 0);
    });
  }

  int get completedAllTime => history.values.fold(0, (a, b) => a + b);
}
