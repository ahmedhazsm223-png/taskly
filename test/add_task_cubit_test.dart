import 'package:to_do_task/home/models/task_model.dart';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:to_do_task/core/cache/cache_helper.dart';
import 'package:to_do_task/core/home_widget/home_widget_service.dart';
import 'package:to_do_task/core/notifications/local_notification_service.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';

/// In-memory storage: no real SharedPreferences needed.
class FakeCache implements CacheHelper {
  final Map<String, Object> data = {};

  @override
  String? getString(String key) => data[key] as String?;
  @override
  Future<bool> setString(String key, String value) async =>
      (data[key] = value) == value;
  @override
  List<String>? getStringList(String key) => data[key] as List<String>?;
  @override
  Future<bool> setStringList(String key, List<String> value) async {
    data[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async => data.remove(key) != null;
  @override
  bool containsKey(String key) => data.containsKey(key);
  @override
  Future<bool> clear() async {
    data.clear();
    return true;
  }

  @override
  bool? getBool(String key) => data[key] as bool?;
  @override
  Future<bool> setBool(String key, bool value) async =>
      (data[key] = value) == value;
  @override
  int? getInt(String key) => data[key] as int?;
  @override
  Future<bool> setInt(String key, int value) async =>
      (data[key] = value) == value;
  @override
  double? getDouble(String key) => data[key] as double?;
  @override
  Future<bool> setDouble(String key, double value) async =>
      (data[key] = value) == value;
}

/// Records what would have been scheduled instead of showing anything.
class FakeNotifications implements LocalNotificationService {
  final Map<int, DateTime> scheduled = {};
  final Set<int> daily = {};
  final Set<int> alarms = {};
  final Map<int, String?> payloads = {};
  int alarmPermissionAsks = 0;

  @override
  Stream<NotificationTap> get taps => const Stream.empty();
  @override
  Future<NotificationTap?> launchPayload() async => null;
  @override
  Future<bool> requestAlarmPermission() async {
    alarmPermissionAsks++;
    return true;
  }

  @override
  Future<void> init() async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    String? payload,
    int number = 1,
  }) async {}
  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime dateTime,
    bool everyDay = false,
    ReminderRepeat repeat = ReminderRepeat.none,
    bool alarm = false,
    String? payload,
    String? openLabel,
  }) async {
    scheduled[id] = dateTime;
    payloads[id] = payload;
    everyDay ? daily.add(id) : daily.remove(id);
    alarm ? alarms.add(id) : alarms.remove(id);
  }

  @override
  Future<void> cancel(int id) async {
    scheduled.remove(id);
    daily.remove(id);
    alarms.remove(id);
  }

  @override
  Future<void> cancelAll() async => scheduled.clear();

  @override
  Future<void> scheduleMessage({
    required int id,
    required String title,
    required String body,
    required DateTime dateTime,
    String? payload,
  }) async {}
}

class FakeHomeWidget implements HomeWidgetService {
  HomeWidgetData? last;

  @override
  Future<void> show(HomeWidgetData data) async => last = data;

  @override
  Future<Uri?> launchedWith() async => null;

  @override
  Stream<Uri?> get clicks => const Stream.empty();
}

void main() {
  late FakeCache cache;
  late FakeNotifications notifications;
  late FakeHomeWidget homeWidget;
  AddTaskCubit newCubit() => AddTaskCubit(
        cache: cache,
        notifications: notifications,
        homeWidget: homeWidget,
      )..loadTasks();

  setUpAll(() => initializeDateFormatting());

  setUp(() {
    cache = FakeCache();
    notifications = FakeNotifications();
    homeWidget = FakeHomeWidget();
  });

  test('migrates tasks saved in the old "a|b|c" format', () {
    cache.data['todolist'] = ['Buy milk|true|Saturday|12/12/2026|3'];
    final cubit = newCubit();
    expect(cubit.tasks.single.title, 'Buy milk');
    expect(cubit.tasks.single.isDone, isTrue);
    expect(cubit.tasks.single.colorIndex, 3);
    expect(cache.data.containsKey('todolist'), isFalse);
  });

  test('tasks are saved and loaded again', () {
    newCubit().addTask('Read', categoryId: 'study');
    final reloaded = newCubit();
    expect(reloaded.tasks.single.title, 'Read');
    expect(reloaded.tasks.single.categoryId, 'study');
  });

  test('completing the last task emits AddTaskAllDone', () {
    final cubit = newCubit()
      ..addTask('A')
      ..addTask('B');
    cubit.toggleDone(cubit.tasks[0].id, true);
    expect(cubit.state, isA<AddTaskSuccess>());
    cubit.toggleDone(cubit.tasks[1].id, true);
    expect(cubit.state, isA<AddTaskAllDone>());
    expect(cubit.currentStreak, 1);
  });

  test('delete + undo puts the task back in the same place', () {
    final cubit = newCubit()
      ..addTask('A')
      ..addTask('B')
      ..addTask('C');
    final removed = cubit.removeTask(cubit.tasks[1].id)!;
    expect(cubit.tasks.map((t) => t.title), ['A', 'C']);
    cubit.restore([removed]);
    expect(cubit.tasks.map((t) => t.title), ['A', 'B', 'C']);
  });

  test('clear completed + undo', () {
    final cubit = newCubit()
      ..addTask('A')
      ..addTask('B');
    cubit.toggleDone(cubit.tasks[0].id, true);
    final removed = cubit.clearCompleted();
    expect(cubit.tasks.map((t) => t.title), ['B']);
    cubit.restore(removed);
    expect(cubit.tasks.map((t) => t.title), ['A', 'B']);
  });

  test('filters and search', () {
    final cubit = newCubit()
      ..addTask('Buy milk', categoryId: 'shopping')
      ..addTask('Write report', categoryId: 'work');
    cubit.toggleDone(cubit.tasks[0].id, true);

    cubit.setFilter(TaskFilter.active);
    expect(cubit.visibleTasks.map((t) => t.title), ['Write report']);

    cubit
      ..setFilter(TaskFilter.all)
      ..setCategoryFilter('shopping');
    expect(cubit.visibleTasks.map((t) => t.title), ['Buy milk']);
    expect(cubit.canReorder, isFalse);

    cubit
      ..setCategoryFilter('shopping') // tap again = off
      ..setQuery('REPORT');
    expect(cubit.visibleTasks.map((t) => t.title), ['Write report']);
  });

  test('reorder moves a task', () {
    final cubit = newCubit()
      ..addTask('A')
      ..addTask('B')
      ..addTask('C');
    cubit.reorder(0, 3); // drag A to the end
    expect(cubit.tasks.map((t) => t.title), ['B', 'C', 'A']);
  });

  test('reminder is scheduled, then cancelled when the task is done', () async {
    final due = DateTime.now().add(const Duration(hours: 2));
    final cubit = newCubit()..addTask('Call mom', dueDate: due);
    final task = cubit.tasks.single;
    await pumpEventQueue();
    expect(notifications.scheduled[task.notificationId()], due);

    cubit.toggleDone(task.id, true);
    await pumpEventQueue();
    expect(notifications.scheduled, isEmpty);
  });

  test('repeating reminder: every 2h from 14:00 until end of day', () async {
    final now = DateTime.now();
    final due = DateTime(now.year, now.month, now.day + 1, 14);
    final cubit = newCubit()
      ..addTask('Drink water', dueDate: due, repeatMinutes: 120);
    final task = cubit.tasks.single;
    // 14, 16, 18, 20, 22 -> 5 reminders
    expect(task.reminderTimes.length, 5);
    await pumpEventQueue();
    expect(notifications.scheduled.length, 5);
    expect(
        notifications.scheduled.values.last, due.add(const Duration(hours: 8)));

    cubit.toggleDone(task.id, true); // done -> all reminders stop
    await pumpEventQueue();
    expect(notifications.scheduled, isEmpty);
  });

  test('turning repeat off leaves a single reminder', () async {
    final now = DateTime.now();
    final due = DateTime(now.year, now.month, now.day + 1, 9);
    final cubit = newCubit()..addTask('Gym', dueDate: due, repeatMinutes: 60);
    await pumpEventQueue();
    expect(notifications.scheduled.length, 15); // 9:00 .. 23:00
    cubit.updateTask(cubit.tasks.single.id, title: 'Gym', dueDate: due);
    await pumpEventQueue();
    expect(notifications.scheduled.length, 1);
  });

  test('today list: overdue and today first, later days left out', () async {
    final cubit = newCubit();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    cubit.addTask('No date');
    cubit.addTask('Tomorrow',
        dueDate: today.add(const Duration(days: 1, hours: 9)));
    cubit.addTask('Late', dueDate: today.subtract(const Duration(days: 2)));
    cubit.addTask('Tonight',
        dueDate: today.add(const Duration(hours: 23, minutes: 30)));
    cubit.addTask('Done today', dueDate: today.add(const Duration(hours: 23)));
    cubit.toggleDone(cubit.tasks.last.id, true);

    expect(
        cubit.todayTasks.map((t) => t.title), ['Late', 'Tonight', 'No date']);

    await cubit.refreshHomeWidget();
    final data = homeWidget.last!;
    expect(data.title, 'Today');
    expect(data.subtitle, '3 left');
    expect(data.rows.map((r) => r.title), ['Late', 'Tonight', 'No date']);
    expect(data.rows.first.isLate, isTrue);
    expect(data.rows.last.time, '');
  });

  test('home widget is updated when tasks change', () async {
    final cubit = newCubit();
    cubit.addTask('Read');
    await Future<void>.delayed(Duration.zero);
    expect(homeWidget.last!.rows.single.title, 'Read');

    cubit.toggleDone(cubit.tasks.single.id, true);
    await Future<void>.delayed(Duration.zero);
    expect(homeWidget.last!.rows, isEmpty);
    expect(homeWidget.last!.emptyText, contains('All done'));
  });

  test('calendar: a task belongs to its due day, or the day it was made', () {
    final cubit = newCubit();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final in3 = today.add(const Duration(days: 3));
    cubit.addTask('Later', dueDate: in3.add(const Duration(hours: 9)));
    cubit.addTask('Earlier', dueDate: in3.add(const Duration(hours: 8)));
    cubit.addTask('Undated');

    expect(cubit.tasksOn(in3).map((t) => t.title), ['Earlier', 'Later']);
    expect(cubit.tasksOn(today).map((t) => t.title), ['Undated']);
    expect(cubit.tasksOn(today.add(const Duration(days: 1))), isEmpty);
  });

  test('daily task finished yesterday is not done today, same time', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final t = Task.create(
      title: 'Read',
      dueDate: yesterday.add(const Duration(hours: 8, minutes: 30)),
      everyDay: true,
    ).copyWith(
        isDone: true,
        completedAt: () => yesterday.add(const Duration(hours: 9)));

    final rolled = t.rolledTo(today);
    expect(rolled.isDone, isFalse);
    expect(rolled.completedAt, isNull);
    expect(rolled.dueDate, today.add(const Duration(hours: 8, minutes: 30)));

    // Finished today: stays done.
    final doneToday = t.copyWith(completedAt: () => now);
    expect(doneToday.rolledTo(today).isDone, isTrue);
  });

  test('daily task is saved and reset when loaded on a new day', () {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1, 7);
    final t = Task.create(title: 'Pray', dueDate: yesterday, everyDay: true)
        .copyWith(isDone: true, completedAt: () => yesterday);
    cache.data['tasks_v2'] = jsonEncode([t.toJson()]);

    final cubit = newCubit();
    final loaded = cubit.tasks.single;
    expect(loaded.everyDay, isTrue);
    expect(loaded.isDone, isFalse);
    expect(AddTaskCubit.sameDay(loaded.dueDate!, now), isTrue);
    expect(loaded.dueDate!.hour, 7);
  });

  test('daily reminder repeats every day, and stays on when done', () async {
    final cubit = newCubit();
    final now = DateTime.now();
    cubit.addTask('Vitamins',
        dueDate: DateTime(now.year, now.month, now.day, 9), everyDay: true);
    final id = cubit.tasks.single.notificationId();
    await pumpEventQueue();
    expect(notifications.daily, contains(id));

    cubit.toggleDone(cubit.tasks.single.id, true);
    // Still scheduled (from tomorrow), still daily.
    await pumpEventQueue();
    expect(notifications.daily, contains(id));
    await pumpEventQueue();
    expect(notifications.scheduled[id]!.isAfter(now), isTrue);
  });

  test('calendar shows a daily task on every day from its start', () {
    final cubit = newCubit();
    cubit.addTask('Walk', everyDay: true);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    expect(
        cubit.tasksOn(today.add(const Duration(days: 5))).single.title, 'Walk');
    expect(cubit.tasksOn(today.subtract(const Duration(days: 1))), isEmpty);
  });

  test('notes and checklist are saved and loaded again', () async {
    final cubit = newCubit();
    cubit.addTask('Trip',
        notes: '  Pack light ',
        subtasks: [Subtask.create('Passport'), Subtask.create('Tickets')]);
    await pumpEventQueue();
    final loaded = newCubit()..loadTasks();
    final t = loaded.tasks.single;
    expect(t.notes, 'Pack light');
    expect(t.subtasks.map((s) => s.title), ['Passport', 'Tickets']);
  });

  test('ticking a checklist item', () {
    final cubit = newCubit();
    cubit.addTask('Trip', subtasks: [Subtask.create('A'), Subtask.create('B')]);
    final t = cubit.tasks.single;
    cubit.toggleSubtask(t.id, t.subtasks.first.id);
    expect(cubit.tasks.single.subtasksDone, 1);
    cubit.toggleSubtask(t.id, t.subtasks.first.id);
    expect(cubit.tasks.single.subtasksDone, 0);
  });

  test('alarm task: scheduled as alarm with the task id, permission asked',
      () async {
    final cubit = newCubit();
    final due = DateTime.now().add(const Duration(hours: 2));
    cubit.addTask('Wake up', dueDate: due, alarm: true);
    cubit.addTask('Call mom', dueDate: due);
    await pumpEventQueue();
    final alarm = cubit.tasks.first, normal = cubit.tasks.last;
    expect(notifications.alarms, contains(alarm.notificationId()));
    expect(notifications.alarms, isNot(contains(normal.notificationId())));
    expect(notifications.payloads[alarm.notificationId()], alarm.id);
    expect(notifications.alarmPermissionAsks, 1);
  });

  test('completeTask (widget / notification Done) saves and stops reminders',
      () async {
    final cubit = newCubit();
    cubit.addTask('Pay bill',
        dueDate: DateTime.now().add(const Duration(hours: 1)));
    await pumpEventQueue();
    final t = cubit.tasks.single;
    await cubit.completeTask(t.id);
    expect(notifications.scheduled, isEmpty);
    final loaded = newCubit()..loadTasks();
    expect(loaded.tasks.single.isDone, isTrue);
  });

  test('home widget rows carry the task id (for the check box)', () async {
    final cubit = newCubit();
    cubit.addTask('Read');
    await pumpEventQueue();
    expect(homeWidget.last!.rows.single.id, cubit.tasks.single.id);
  });

  test('a new day resets the checklist of a daily task', () {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final t = Task(
      id: '1',
      title: 'Stretch',
      createdAt: yesterday,
      everyDay: true,
      isDone: true,
      completedAt: yesterday,
      subtasks: const [Subtask(id: 'a', title: 'Neck', isDone: true)],
    );
    final now = DateTime.now();
    final rolled = t.rolledTo(DateTime(now.year, now.month, now.day));
    expect(rolled.isDone, isFalse);
    expect(rolled.subtasks.single.isDone, isFalse);
  });
}
