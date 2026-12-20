import 'package:to_do_task/core/holidays/holidays.dart';
import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:async';
import 'package:to_do_task/core/update/app_update.dart';
import 'package:to_do_task/core/update/inbox.dart';
import 'package:to_do_task/core/security/app_lock.dart';
import 'package:to_do_task/core/cloud/cloud_sync.dart';
import 'package:to_do_task/home/widgets/update_sheet.dart';

import 'package:to_do_task/home/widgets/task_more_sheet.dart';
import 'package:to_do_task/home/widgets/task_action.dart';
import 'package:to_do_task/home/widgets/daily_done_sheet.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/home_widget/app_home_widget.dart';
import 'package:to_do_task/core/notifications/app_local_notifications.dart';
import 'package:to_do_task/core/settings/settings_cubit.dart';
import 'package:to_do_task/core/notifications/local_notification_service.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/layout/responsive.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/utils/keyboard.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';
import 'package:to_do_task/home/models/task_model.dart';
import 'package:to_do_task/home/pages/alarm_page.dart';
import 'package:to_do_task/home/pages/calendar_page.dart';
import 'package:to_do_task/home/pages/focus_page.dart';
import 'package:to_do_task/home/pages/wins_page.dart';
import 'package:to_do_task/home/widgets/home_extras.dart';
import 'package:to_do_task/home/widgets/app_snack_bar.dart';
import 'package:to_do_task/home/widgets/celebration_dialog.dart';
import 'package:to_do_task/home/widgets/empty_state.dart';
import 'package:to_do_task/home/widgets/filter_bar.dart';
import 'package:to_do_task/home/widgets/floating_button_widget.dart';
import 'package:to_do_task/home/widgets/home_header.dart';
import 'package:to_do_task/home/widgets/progress_card.dart';
import 'package:to_do_task/home/widgets/settings_sheet.dart';
import 'package:to_do_task/home/widgets/task_card.dart';
import 'package:to_do_task/home/widgets/task_editor_sheet.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AddTaskCubit()..loadTasks(),
      child: const HomePageBody(),
    );
  }
}

class HomePageBody extends StatefulWidget {
  const HomePageBody({super.key});

  @override
  State<HomePageBody> createState() => _HomePageBodyState();
}

class _HomePageBodyState extends State<HomePageBody>
    with WidgetsBindingObserver {
  final TextEditingController controller = TextEditingController();
  final TextEditingController searchController = TextEditingController();
  bool searching = false;
  StreamSubscription<Uri?>? _widgetClicks;
  StreamSubscription<NotificationTap>? _notificationTaps;

  AddTaskCubit get cubit => context.read<AddTaskCubit>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The home screen widget's "+" button opens the new-task sheet.
    final homeWidget = AppHomeWidget.instance;
    homeWidget.launchedWith().then(_onWidgetLink);
    _widgetClicks = homeWidget.clicks.listen(_onWidgetLink);
    // A tapped reminder (or a ringing alarm) opens the app.
    final notifications = AppLocalNotifications.instance;
    notifications.launchPayload().then(_onLaunchTap);
    _notificationTaps = notifications.taps.listen(_onNotificationTap);
    // Cloud save: uploads a few seconds after each change (when on).
    _cloudCubit = cubit;
    CloudSync.instance.attach(_cloudCubit);
    // A new message: also a phone notification, which puts a dot on
    // Taskly's app icon until the messages are opened.
    Inbox.instance.onNew = _notifyMessage;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppFirebase.instance.setProp('app_lang', context.tr.isAr ? 'ar' : 'en');
      // Ramadan, Eid, White Days…: reminders for the next 60 days.
      Holidays.instance.scheduleReminders(ar: context.tr.isAr);
      AppFirebase.instance.setProp(
          'tasks_count', '${context.read<AddTaskCubit>().tasks.length}');
    });
    // "New update ready" / your message from Remote Config.
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) checkForUpdateOnStart(context);
    });
  }

  late final AddTaskCubit _cloudCubit;

  static const _inboxPayload = 'inbox';

  void _notifyMessage(InboxMessage message) {
    if (!mounted) return;
    final tr = context.tr;
    AppLocalNotifications.instance.showNow(
      id: Inbox.notificationId,
      title: tr.updNote,
      body: message.text(tr.isAr),
      payload: _inboxPayload,
      number: Inbox.instance.unread,
    );
  }

  /// Back on screen: tasks may have been finished from the home screen
  /// widget or a notification while away, and it may be a new day.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Back on the home screen: get new messages from Remote Config now,
    // and download a new patch (the gear then shows a red dot).
    AppUpdate.instance.check(now: true);
    checkForPatch(context);
    SharedPrefHelper.reload().then((_) {
      if (mounted) cubit.loadTasks();
    });
  }

  static const _lastLaunchKey = 'last_launch_tap';

  /// The notification that started Taskly. Android can start Taskly again
  /// later with that same old tap (after it closed the app in the
  /// background): run it only once, so an old "Open Calculator" doesn't
  /// open the app again by itself.
  void _onLaunchTap(NotificationTap? tap) {
    if (tap == null) return;
    final prefs = SharedPrefHelper.instance;
    final key = '${tap.id}|${tap.actionId}|${tap.payload}';
    final last = prefs.getString(_lastLaunchKey) ?? '';
    final sep = last.lastIndexOf('@');
    if (sep > 0 && last.substring(0, sep) == key) {
      final at = int.tryParse(last.substring(sep + 1)) ?? 0;
      final age = DateTime.now().millisecondsSinceEpoch - at;
      if (age < const Duration(hours: 3).inMilliseconds) return;
    }
    prefs.setString(
        _lastLaunchKey, '$key@${DateTime.now().millisecondsSinceEpoch}');
    _onNotificationTap(tap);
  }

  /// An alarm task's notification opened the app: show the alarm screen.
  void _onNotificationTap(NotificationTap? tap) {
    if (tap != null) {
      AppFirebase.instance.log('notification_tap', {
        'button': tap.actionId ?? 'body',
        'kind': tap.payload ?? 'task',
      });
    }
    if (tap == null || !mounted) return;
    // "Update downloaded ✨" notification: open App updates.
    if (tap.payload == updatePayload) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      showUpdateSheet(context);
      return;
    }
    // "Eid al-Fitr tomorrow" notification: open the calendar.
    if (tap.payload == 'holiday') {
      Navigator.of(context).popUntil((r) => r.isFirst);
      openCalendar();
      return;
    }
    // "Message from Taskly" notification: open the messages.
    if (tap.payload == _inboxPayload) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      showInboxSheet(context);
      return;
    }
    // "📞 Call Dr. Ahmed" button on a reminder: stop it and open the action.
    if (tap.actionId == AppLocalNotifications.openAction) {
      final found = cubit.fromPayload(tap.payload);
      final action = found?.step?.action ?? found?.task.action;
      if (found != null && action != null) {
        cubit.stopAlarm(found.task.id, tap.id);
        runTaskAction(context, action);
        // No password for this: close Taskly's fingerprint prompt so it
        // doesn't cover the app that just opened (it can start a moment
        // later, so once more after a short wait).
        AppLock.instance.cancelPrompt();
        Future.delayed(
            const Duration(milliseconds: 700), AppLock.instance.cancelPrompt);
        Future.delayed(
            const Duration(milliseconds: 1500), AppLock.instance.cancelPrompt);
      }
      return;
    }
    if (tap.actionId != null) return; // buttons are handled in the background
    final found = cubit.fromPayload(tap.payload);
    if (found == null) return;
    final task = found.task;
    final step = found.step;
    if (step != null) {
      // A checklist step's alarm: the alarm screen shows the step.
      if (!step.alarm || step.isDone) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      Navigator.of(context).push(AlarmPage.route(
        task: task.copyWith(
            title: step.title, notes: task.title, action: () => step.action),
        onStop: () => cubit.stopAlarm(task.id, tap.id),
        onDone: () {
          cubit.stopAlarm(task.id, tap.id);
          cubit.completeSubtask(task.id, step.id);
        },
      ));
      return;
    }
    if (!task.alarm || task.isDone) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    Navigator.of(context).push(AlarmPage.route(
      task: task,
      onStop: () => cubit.stopAlarm(task.id, tap.id),
      onDone: () {
        cubit.stopAlarm(task.id, tap.id);
        cubit.toggleDone(task.id, true);
      },
    ));
  }

  void _onWidgetLink(Uri? uri) {
    if (uri == null || !mounted) return;
    if (uri.host == AppHomeWidget.addTaskUri.host) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      addWithDetails();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _widgetClicks?.cancel();
    _notificationTaps?.cancel();
    if (Inbox.instance.onNew == _notifyMessage) Inbox.instance.onNew = null;
    CloudSync.instance.detach(_cloudCubit);
    controller.dispose();
    searchController.dispose();
    super.dispose();
  }

  // ── Actions ────────────────────────────────────────────────
  void quickAdd() {
    // Nothing typed yet: open the full "New task" sheet instead.
    if (controller.text.trim().isEmpty) {
      addWithDetails();
      return;
    }
    cubit.addTask(controller.text);
    controller.clear();
    hideKeyboard();
  }

  Future<void> addWithDetails() async {
    hideKeyboard();
    final draft = await showTaskEditor(context, initialTitle: controller.text);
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
    controller.clear();
  }

  Future<void> edit(Task task) async {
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

  void delete(Task task) {
    hideKeyboard();
    final removed = cubit.removeTask(task.id);
    if (removed == null) return;
    showAppSnackBar(
      context,
      context.tr.taskDeleted,
      actionLabel: context.tr.undo,
      onAction: () => cubit.restore([removed]),
    );
  }

  void clearCompleted() {
    hideKeyboard();
    final removed = cubit.clearCompleted();
    if (removed.isEmpty) return;
    showAppSnackBar(
      context,
      context.tr.tasksCleared(removed.length),
      actionLabel: context.tr.undo,
      onAction: () => cubit.restore(removed),
    );
  }

  void toggleSearch() {
    hideKeyboard();
    setState(() => searching = !searching);
    if (!searching) {
      searchController.clear();
      cubit.setQuery('');
    }
  }

  Future<void> openCalendar() async {
    hideKeyboard();
    await Navigator.push(context, CalendarPage.route(cubit));
    hideKeyboard();
  }

  Future<void> openFocus() async {
    hideKeyboard();
    await Navigator.push(context, FocusPage.route(cubit, onEdit: edit));
    hideKeyboard();
  }

  Future<void> openWins() async {
    hideKeyboard();
    await Navigator.push(context, WinsPage.route(cubit));
  }

  Future<void> openSettings() async {
    hideKeyboard();
    await showSettingsSheet(context, tasks: cubit);
    hideKeyboard();
  }

  // ── UI ─────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    // Reminder notifications use the current language.
    cubit.reminderLabel = context.tr.reminder;
    AppLocalNotifications.instance
      ..doneLabel = context.tr.doneShort
      ..stopLabel = context.tr.stop
      ..snoozeLabel = context.tr.snooze15;
    cubit.strings = context.tr;

    return BlocConsumer<AddTaskCubit, AddTaskState>(
      listenWhen: (_, state) => state is AddTaskAllDone,
      listener: (context, _) => showCelebration(context),
      builder: (context, state) {
        return GestureDetector(
          onTap: hideKeyboard,
          child: Scaffold(
            body: SafeArea(
              bottom: false,
              // On tablets / landscape keep a centered, readable column.
              child: MaxWidthBox(
                // SliverAppBar header that shrinks while the list scrolls.
                child: NestedScrollView(
                  headerSliverBuilder: (context, _) => [
                    HomeHeader(
                      name: context.select<SettingsCubit, String>(
                          (c) => c.state.userName),
                      streak: cubit.currentStreak,
                      searching: searching,
                      onSearch: toggleSearch,
                      onCalendar: openCalendar,
                      onSettings: openSettings,
                    ),
                    SliverToBoxAdapter(
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                        child: searching
                            ? _searchField()
                            : const SizedBox(width: double.infinity),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 8)),
                  ],
                  body: _taskList(),
                ),
              ),
            ),
            floatingActionButtonLocation:
                FloatingActionButtonLocation.centerFloat,
            floatingActionButton: MaxWidthBox(
              alignment: Alignment.bottomCenter,
              child: FloatingButtonWidget(
                controller: controller,
                onPressed: quickAdd,
                onDetails: addWithDetails,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _searchField() {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: TextField(
        controller: searchController,
        autofocus: true,
        onChanged: cubit.setQuery,
        style: TextStyle(color: p.textPrimary),
        decoration: InputDecoration(
          hintText: context.tr.searchHint,
          hintStyle: TextStyle(color: p.textHint),
          prefixIcon: Icon(CupertinoIcons.search, color: p.textSecondary),
          filled: true,
          fillColor: p.surface,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(26),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _taskList() {
    final p = context.palette;
    final tr = context.tr;

    if (cubit.tasks.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 120),
          child: EmptyState(
              title: tr.emptyTitle, body: tr.emptyBody, emoji: 'e_seed'),
        ),
      );
    }

    final visible = cubit.visibleTasks;
    final ongoing = OngoingCards.pick(cubit.tasks);
    const padding = EdgeInsets.fromLTRB(20, 8, 20, 120);
    final header = Column(
      children: [
        // Tap: "Today's wins" (the tasks you finished today, as cards).
        GestureDetector(
          onTap: openWins,
          child: ProgressCard(
            done: cubit.doneCount,
            total: cubit.tasks.length,
            goal: cubit.dailyGoal,
            doneToday: cubit.doneToday,
          ),
        ),
        if (ongoing.isNotEmpty) ...[
          _SectionTitle(tr.ongoing),
          OngoingCards(tasks: ongoing, onOpen: edit),
          const SizedBox(height: 8),
        ],
        if (cubit.tasks.any((t) => t.categoryId != null)) ...[
          _SectionTitle(tr.categories),
          CategoryCards(
            tasks: cubit.tasks,
            selectedId: cubit.categoryFilter,
            onSelect: cubit.setCategoryFilter,
          ),
          const SizedBox(height: 14),
        ],
        const SizedBox(height: 6),
        Row(
          children: [
            // Clip, so the chips don't slide under the round button.
            Expanded(
              child: ClipRect(
                child: FilterBar(cubit: cubit, onClear: clearCompleted),
              ),
            ),
            const SizedBox(width: 8),
            _FocusButton(onTap: openFocus),
          ],
        ),
        const SizedBox(height: 6),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 28),
            child: EmptyState(
              title: tr.noResultsTitle,
              body: tr.noResultsBody,
              compact: true,
              emoji: 'e_sun',
            ),
          ),
      ],
    );

    Widget card(Task t) => TaskCard(
          key: ValueKey(t.id),
          task: t,
          colorPickerOpen: cubit.colorPickerTaskId == t.id,
          onToggle: (v) {
            hideKeyboard();
            checkTask(context, cubit, t, v);
          },
          onEdit: () => edit(t),
          onDelete: () => delete(t),
          onColorButton: () {
            hideKeyboard();
            cubit.toggleColorPicker(t.id);
          },
          onColorPicked: (i) => cubit.changeColor(t.id, i),
          onSubtaskToggle: (id) => cubit.toggleSubtask(t.id, id),
          onPin: () => cubit.togglePin(t.id),
          onMore: () => showTaskMoreSheet(context, cubit, t),
        );

    // Long-press and drag to reorder (only on the full, unfiltered list).
    if (cubit.canReorder) {
      return ReorderableListView.builder(
        padding: padding,
        header: header,
        footer: cubit.tasks.length > 1
            ? Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Center(
                  child: Text(
                    tr.dragHint,
                    style: TextStyle(fontSize: 12, color: p.textHint),
                  ),
                ),
              )
            : null,
        itemCount: visible.length,
        itemBuilder: (_, i) => card(visible[i]),
        onReorder: cubit.reorder,
        proxyDecorator: (child, _, anim) => AnimatedBuilder(
          animation: anim,
          builder: (_, c) => Transform.scale(
            scale: 1 + 0.03 * Curves.easeOut.transform(anim.value),
            child: Material(type: MaterialType.transparency, child: c),
          ),
          child: child,
        ),
      );
    }

    return ListView(
      padding: padding,
      children: [header, ...visible.map(card)],
    );
  }
}

/// Round button that opens Focus mode (today's tasks as swipe cards).
class _FocusButton extends StatelessWidget {
  const _FocusButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: context.tr.focus,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: p.primary,
            shape: BoxShape.circle,
            boxShadow: p.shadow,
          ),
          child: Icon(CupertinoIcons.square_stack_3d_up_fill,
              size: 18, color: p.onPrimary),
        ),
      ),
    );
  }
}

/// Small bold title above a home section ("In progress", "Categories").
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: context.palette.textPrimary,
          ),
        ),
      ),
    );
  }
}
