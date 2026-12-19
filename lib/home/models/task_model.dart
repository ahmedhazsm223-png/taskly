import 'package:flutter/foundation.dart';

/// One small step inside a task (a checklist item). It can have its own
/// reminder time: a notification, or a ringing alarm.
@immutable
class Subtask {
  const Subtask({
    required this.id,
    required this.title,
    this.isDone = false,
    this.time,
    this.alarm = false,
    this.action,
  });

  final String id;
  final String title;
  final bool isDone;

  /// One-tap action for this step (call, WhatsApp, link, app), or null.
  final TaskAction? action;

  /// When to remind about this step, or null for no reminder.
  /// In a daily task only the hour and minute matter.
  final DateTime? time;

  /// true = ring like an alarm clock, false = a normal notification.
  final bool alarm;

  static int _seq = 0;
  factory Subtask.create(String title) => Subtask(
        id: '${DateTime.now().microsecondsSinceEpoch}-s${_seq++}',
        title: title,
      );

  Subtask copyWith({
    String? title,
    bool? isDone,
    DateTime? Function()? time,
    bool? alarm,
    TaskAction? Function()? action,
  }) =>
      Subtask(
        id: id,
        title: title ?? this.title,
        isDone: isDone ?? this.isDone,
        time: time != null ? time() : this.time,
        alarm: alarm ?? this.alarm,
        action: action != null ? action() : this.action,
      );

  /// The same step with its time moved to [day] (same hour and minute).
  Subtask onDay(DateTime day) {
    final t = time;
    if (t == null) return this;
    return copyWith(
        time: () => DateTime(day.year, day.month, day.day, t.hour, t.minute));
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isDone': isDone,
        if (time != null) 'time': time!.toIso8601String(),
        if (alarm) 'alarm': true,
        if (action != null) 'action': action!.toJson(),
      };

  factory Subtask.fromJson(Map<String, dynamic> json) => Subtask(
        id: json['id'] as String,
        title: json['title'] as String,
        isDone: json['isDone'] as bool? ?? false,
        time: json['time'] is String
            ? DateTime.tryParse(json['time'] as String)
            : null,
        alarm: json['alarm'] as bool? ?? false,
        action: TaskAction.fromJson(json['action']),
      );

  @override
  bool operator ==(Object other) =>
      other is Subtask &&
      other.id == id &&
      other.title == title &&
      other.isDone == isDone &&
      other.time == time &&
      other.alarm == alarm &&
      other.action == action;

  @override
  int get hashCode => Object.hash(id, title, isDone, time, alarm, action);
}

/// What a task's quick action does.
enum TaskActionKind { call, whatsapp, link, app }

/// A task can open something with one tap: call a number, write on
/// WhatsApp, open a link, or open another app ("Call the doctor at 12:05").
@immutable
class TaskAction {
  const TaskAction({required this.kind, required this.value, this.label = ''});

  final TaskActionKind kind;

  /// The phone number, the link, or the app's package name.
  final String value;

  /// Shown on the button: the app's name or the contact's name.
  final String label;

  /// The phone's country calling code without "+" (e.g. "20" for Egypt),
  /// set at start from the SIM card. Used when a number has no "+20".
  static String countryCode = '20';

  /// A number in full international form, digits only:
  /// "+20 122…" / "0020 122…" → "20122…"; "0122…" or "122…" → "20122…".
  static String internationalDigits(String number) {
    final raw = number.trim();
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (raw.startsWith('+')) return digits;
    if (digits.startsWith('00')) return digits.substring(2);
    if (digits.startsWith('0')) return '$countryCode${digits.substring(1)}';
    // Short numbers without a code (e.g. "1221524469") get one too.
    if (digits.length <= 10) return '$countryCode$digits';
    return digits;
  }

  /// The link to open (null for [TaskActionKind.app]).
  String? get uri => switch (kind) {
        TaskActionKind.call => 'tel:${value.replaceAll(RegExp(r'[^0-9+]'), '')}',
        TaskActionKind.whatsapp => 'https://wa.me/${internationalDigits(value)}',
        TaskActionKind.link =>
          value.contains('://') ? value : 'https://$value',
        TaskActionKind.app => null,
      };

  Map<String, dynamic> toJson() =>
      {'kind': kind.name, 'value': value, 'label': label};

  static TaskAction? fromJson(Object? json) {
    if (json is! Map) return null;
    final kind = TaskActionKind.values
        .where((k) => k.name == json['kind'])
        .firstOrNull;
    final value = json['value'];
    if (kind == null || value is! String || value.isEmpty) return null;
    return TaskAction(
        kind: kind, value: value, label: json['label'] as String? ?? '');
  }

  @override
  bool operator ==(Object other) =>
      other is TaskAction &&
      other.kind == kind &&
      other.value == value &&
      other.label == label;

  @override
  int get hashCode => Object.hash(kind, value, label);
}

/// Something that happened to a task (its history).
enum TaskEventKind {
  created,
  edited,
  postponed,
  completed,
  reopened,
  archived,
  restored,
  focused,
}

@immutable
class TaskEvent {
  const TaskEvent(this.kind, this.at);

  final TaskEventKind kind;
  final DateTime at;

  Map<String, dynamic> toJson() => {'k': kind.name, 'at': at.toIso8601String()};

  static TaskEvent? fromJson(Object? j) {
    if (j is! Map) return null;
    final kind = TaskEventKind.values
        .where((k) => k.name == j['k'])
        .firstOrNull;
    final at = DateTime.tryParse('${j['at']}');
    return kind == null || at == null ? null : TaskEvent(kind, at);
  }

  @override
  bool operator ==(Object other) =>
      other is TaskEvent && other.kind == kind && other.at == at;

  @override
  int get hashCode => Object.hash(kind, at);
}

/// How important a task is. [none] = not set.
enum TaskPriority {
  none,
  low,
  medium,
  high;

  static TaskPriority parse(Object? v) => TaskPriority.values
      .firstWhere((p) => p.name == v, orElse: () => TaskPriority.none);
}

/// One to-do item.
@immutable
class Task {
  const Task({
    required this.id,
    required this.title,
    required this.createdAt,
    this.isDone = false,
    this.colorIndex = 0,
    this.categoryId,
    this.dueDate,
    this.repeatMinutes,
    this.completedAt,
    this.everyDay = false,
    this.notes = '',
    this.subtasks = const [],
    this.alarm = false,
    this.voice,
    this.attachments = const [],
    this.action,
    this.priority = TaskPriority.none,
    this.pinned = false,
    this.weekdays = const [],
    this.monthDay,
    this.remindBefore = 0,
    this.log = const [],
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final bool isDone;

  /// Index into `AppPalette.taskAccents`.
  final int colorIndex;

  /// Id of a [TaskCategory], or null for no category.
  final String? categoryId;

  /// Due date + time. A reminder fires at this moment.
  final DateTime? dueDate;

  /// Repeat the reminder every N minutes until the end of the due day.
  /// null = remind only once.
  final int? repeatMinutes;
  final DateTime? completedAt;

  /// A daily task: it becomes "not done" again every new day, and its
  /// reminder rings every day at the same time.
  final bool everyDay;

  /// Free text details ("Buy the blue one, size M").
  final String notes;

  /// Checklist of small steps.
  final List<Subtask> subtasks;

  /// true = ring like an alarm clock (loud, keeps ringing, shows on the
  /// lock screen). false = a normal notification with sound.
  final bool alarm;

  /// A recorded voice note (file + length), or null.
  final VoiceNote? voice;

  /// Photos, videos and files attached to the task.
  final List<Attachment> attachments;

  /// One-tap action: call, WhatsApp, link or another app. Or null.
  final TaskAction? action;

  /// High / Medium / Low (a colored flag on the card).
  final TaskPriority priority;

  /// Pinned tasks always stay at the top of the list.
  final bool pinned;

  /// For a repeating task ([everyDay]): the weekdays it repeats on
  /// (1 = Monday … 7 = Sunday). Empty = every day.
  final List<int> weekdays;

  /// For a repeating task: repeats every month on this day (1-31).
  final int? monthDay;

  /// Minutes before the due time to remind (0 = at the time).
  final int remindBefore;

  /// What happened to the task: created, edited, postponed, completed…
  final List<TaskEvent> log;

  bool get isWeekly => everyDay && monthDay == null && weekdays.isNotEmpty;
  bool get isMonthly => everyDay && monthDay != null;

  /// For a repeating task: does it happen on [day]?
  bool occursOn(DateTime day) {
    if (!everyDay) return false;
    if (monthDay != null) {
      // On short months, "the 31st" is the last day of the month.
      final last = DateTime(day.year, day.month + 1, 0).day;
      return day.day == (monthDay! > last ? last : monthDay!);
    }
    return weekdays.isEmpty || weekdays.contains(day.weekday);
  }

  /// Was this task ticked on [day]? A daily task is done or not on each
  /// day by itself: today from [isDone], earlier days from its history.
  bool doneOn(DateTime day) {
    bool same(DateTime a) =>
        a.year == day.year && a.month == day.month && a.day == day.day;
    if (isDone && completedAt != null && same(completedAt!)) return true;
    for (final e in log.reversed) {
      if (!same(e.at)) continue;
      if (e.kind == TaskEventKind.completed) return true;
      if (e.kind == TaskEventKind.reopened) return false;
    }
    return false;
  }

  /// A daily task as it looks on [day] in the calendar: that day's time
  /// and that day's done state (not today's).
  Task viewOn(DateTime day) {
    final d = dueDate;
    return copyWith(
      isDone: doneOn(day),
      dueDate: d == null
          ? null
          : () => DateTime(day.year, day.month, day.day, d.hour, d.minute),
    );
  }

  /// For a repeating task: the first day on or after [from] it happens.
  DateTime nextDay(DateTime from) {
    var d = DateTime(from.year, from.month, from.day);
    for (var i = 0; i < 400 && !occursOn(d); i++) {
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return d;
  }

  /// The same task with one more history event (keeps the last 50).
  Task logged(TaskEventKind kind, [DateTime? at]) {
    final list = [...log, TaskEvent(kind, at ?? DateTime.now())];
    return copyWith(
        log: list.length > 50 ? list.sublist(list.length - 50) : list);
  }

  int get subtasksDone => subtasks.where((s) => s.isDone).length;

  /// Most reminders one task can have in a day.
  static const int maxReminders = 48;

  /// Notification id of reminder number [k] (0 = the first one).
  int notificationId([int k = 0]) => (id.hashCode + k) & 0x7fffffff;

  /// The "still not done" reminder, an hour after the due time.
  int get overdueNotificationId => '$id/overdue'.hashCode & 0x7fffffff;

  /// The reminder shown again after "Snooze".
  int get snoozeNotificationId => '$id/snooze'.hashCode & 0x7fffffff;

  /// Notification id of a checklist step's reminder.
  int stepNotificationId(Subtask st) =>
      '$id/${st.id}'.hashCode & 0x7fffffff;

  /// Notification payload of a step reminder: "taskId#stepId".
  static const String stepSeparator = '#';
  String stepPayload(Subtask st) => '$id$stepSeparator${st.id}';

  /// Every moment a reminder should fire: the due time, then every
  /// [repeatMinutes] until 23:59 of that day.
  List<DateTime> get reminderTimes => reminderTimesFor(dueDate, repeatMinutes);

  static List<DateTime> reminderTimesFor(DateTime? due, int? repeatMinutes) {
    if (due == null) return const [];
    if (repeatMinutes == null || repeatMinutes <= 0) return [due];
    final endOfDay = DateTime(due.year, due.month, due.day, 23, 59);
    final times = <DateTime>[];
    for (var t = due;
        !t.isAfter(endOfDay) && times.length < maxReminders;
        t = t.add(Duration(minutes: repeatMinutes))) {
      times.add(t);
    }
    return times;
  }

  bool get isOverdue =>
      !isDone && dueDate != null && dueDate!.isBefore(DateTime.now());

  /// For a daily task: the same task moved to [day] (same time of day),
  /// and not done any more if it was finished on an earlier day.
  Task rolledTo(DateTime day) {
    final finishedEarlier = isDone &&
        completedAt != null &&
        DateTime(completedAt!.year, completedAt!.month, completedAt!.day)
            .isBefore(day);
    final d = dueDate;
    return copyWith(
      isDone: finishedEarlier ? false : isDone,
      completedAt: finishedEarlier ? () => null : null,
      // A new day: the checklist starts again too.
      subtasks: [
        for (final st in subtasks)
          (finishedEarlier ? st.copyWith(isDone: false) : st).onDay(day),
      ],
      dueDate: d == null
          ? null
          : () => DateTime(day.year, day.month, day.day, d.hour, d.minute),
    );
  }

  static int _seq = 0;

  factory Task.create({
    required String title,
    String? categoryId,
    DateTime? dueDate,
    int? repeatMinutes,
    int colorIndex = 0,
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
    final now = DateTime.now();
    return Task(
      id: '${now.microsecondsSinceEpoch}-${_seq++}',
      title: title,
      createdAt: now,
      categoryId: categoryId,
      dueDate: dueDate,
      repeatMinutes: repeatMinutes,
      colorIndex: colorIndex,
      everyDay: everyDay,
      notes: notes,
      subtasks: subtasks,
      alarm: alarm,
      voice: voice,
      attachments: attachments,
      action: action,
      priority: priority,
      weekdays: weekdays,
      monthDay: monthDay,
      remindBefore: remindBefore,
      log: [TaskEvent(TaskEventKind.created, now)],
    );
  }

  Task copyWith({
    String? title,
    bool? isDone,
    int? colorIndex,
    String? Function()? categoryId,
    DateTime? Function()? dueDate,
    int? Function()? repeatMinutes,
    DateTime? Function()? completedAt,
    bool? everyDay,
    String? notes,
    List<Subtask>? subtasks,
    bool? alarm,
    VoiceNote? Function()? voice,
    List<Attachment>? attachments,
    TaskAction? Function()? action,
    TaskPriority? priority,
    bool? pinned,
    List<int>? weekdays,
    int? Function()? monthDay,
    int? remindBefore,
    List<TaskEvent>? log,
  }) {
    return Task(
      id: id,
      createdAt: createdAt,
      title: title ?? this.title,
      isDone: isDone ?? this.isDone,
      colorIndex: colorIndex ?? this.colorIndex,
      categoryId: categoryId != null ? categoryId() : this.categoryId,
      dueDate: dueDate != null ? dueDate() : this.dueDate,
      repeatMinutes:
          repeatMinutes != null ? repeatMinutes() : this.repeatMinutes,
      completedAt: completedAt != null ? completedAt() : this.completedAt,
      everyDay: everyDay ?? this.everyDay,
      notes: notes ?? this.notes,
      subtasks: subtasks ?? this.subtasks,
      alarm: alarm ?? this.alarm,
      voice: voice != null ? voice() : this.voice,
      attachments: attachments ?? this.attachments,
      action: action != null ? action() : this.action,
      priority: priority ?? this.priority,
      pinned: pinned ?? this.pinned,
      weekdays: weekdays ?? this.weekdays,
      monthDay: monthDay != null ? monthDay() : this.monthDay,
      remindBefore: remindBefore ?? this.remindBefore,
      log: log ?? this.log,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'isDone': isDone,
        'colorIndex': colorIndex,
        'categoryId': categoryId,
        'dueDate': dueDate?.toIso8601String(),
        'repeatMinutes': repeatMinutes,
        'completedAt': completedAt?.toIso8601String(),
        'everyDay': everyDay,
        'notes': notes,
        'subtasks': subtasks.map((s) => s.toJson()).toList(),
        'alarm': alarm,
        if (voice != null) 'voice': voice!.toJson(),
        if (attachments.isNotEmpty)
          'attachments': attachments.map((a) => a.toJson()).toList(),
        if (action != null) 'action': action!.toJson(),
        if (priority != TaskPriority.none) 'priority': priority.name,
        if (pinned) 'pinned': true,
        if (weekdays.isNotEmpty) 'weekdays': weekdays,
        if (monthDay != null) 'monthDay': monthDay,
        if (remindBefore != 0) 'remindBefore': remindBefore,
        if (log.isNotEmpty) 'log': log.map((e) => e.toJson()).toList(),
      };

  factory Task.fromJson(Map<String, dynamic> json) => Task(
        id: json['id'] as String,
        title: json['title'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        isDone: json['isDone'] as bool? ?? false,
        colorIndex: json['colorIndex'] as int? ?? 0,
        categoryId: json['categoryId'] as String?,
        dueDate: _date(json['dueDate']),
        repeatMinutes: json['repeatMinutes'] as int?,
        completedAt: _date(json['completedAt']),
        everyDay: json['everyDay'] as bool? ?? false,
        notes: json['notes'] as String? ?? '',
        subtasks: (json['subtasks'] as List? ?? const [])
            .map((e) => Subtask.fromJson(e as Map<String, dynamic>))
            .toList(),
        alarm: json['alarm'] as bool? ?? false,
        voice: json['voice'] is Map
            ? VoiceNote.fromJson(json['voice'] as Map<String, dynamic>)
            : null,
        attachments: (json['attachments'] as List? ?? const [])
            .map((e) => Attachment.fromJson(e as Map<String, dynamic>))
            .toList(),
        action: TaskAction.fromJson(json['action']),
        priority: TaskPriority.parse(json['priority']),
        pinned: json['pinned'] as bool? ?? false,
        weekdays: [
          for (final d in json['weekdays'] as List? ?? const [])
            if (d is int) d,
        ],
        monthDay: json['monthDay'] as int?,
        remindBefore: json['remindBefore'] as int? ?? 0,
        log: [
          for (final e in json['log'] as List? ?? const [])
            if (TaskEvent.fromJson(e) case final ev?) ev,
        ],
      );

  static DateTime? _date(Object? v) =>
      v is String ? DateTime.tryParse(v) : null;
}

/// A voice recording saved on the phone, attached to a task.
@immutable
class VoiceNote {
  const VoiceNote({required this.path, required this.ms});

  /// Full path of the audio file (.m4a).
  final String path;

  /// Length in milliseconds.
  final int ms;

  Map<String, dynamic> toJson() => {'path': path, 'ms': ms};

  factory VoiceNote.fromJson(Map<String, dynamic> json) => VoiceNote(
        path: json['path'] as String,
        ms: json['ms'] as int? ?? 0,
      );

  @override
  bool operator ==(Object other) =>
      other is VoiceNote && other.path == path && other.ms == ms;

  @override
  int get hashCode => Object.hash(path, ms);
}

/// What kind of attachment: shown as a picture, a video tile, or a file.
enum AttachmentKind { image, video, file }

/// A photo, video or file attached to a task. The app keeps its own copy
/// (in its private folder), so it still works if the original is deleted.
@immutable
class Attachment {
  const Attachment({
    required this.path,
    required this.name,
    required this.kind,
    this.bytes = 0,
  });

  final String path;
  final String name;
  final AttachmentKind kind;

  /// File size.
  final int bytes;

  static AttachmentKind kindOf(String name) {
    final ext = name.split('.').last.toLowerCase();
    if (const ['jpg', 'jpeg', 'png', 'gif', 'webp', 'heic', 'bmp']
        .contains(ext)) {
      return AttachmentKind.image;
    }
    if (const ['mp4', 'mov', 'm4v', '3gp', 'webm', 'mkv', 'avi']
        .contains(ext)) {
      return AttachmentKind.video;
    }
    return AttachmentKind.file;
  }

  Map<String, dynamic> toJson() =>
      {'path': path, 'name': name, 'kind': kind.name, 'bytes': bytes};

  factory Attachment.fromJson(Map<String, dynamic> json) => Attachment(
        path: json['path'] as String,
        name: json['name'] as String? ?? '',
        kind: AttachmentKind.values.firstWhere(
          (k) => k.name == json['kind'],
          orElse: () => AttachmentKind.file,
        ),
        bytes: json['bytes'] as int? ?? 0,
      );

  @override
  bool operator ==(Object other) => other is Attachment && other.path == path;

  @override
  int get hashCode => path.hashCode;
}
