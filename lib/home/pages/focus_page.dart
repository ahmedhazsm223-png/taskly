import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:to_do_task/home/widgets/daily_done_sheet.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/layout/responsive.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';
import 'package:to_do_task/home/models/task_model.dart';
import 'package:to_do_task/home/widgets/circle_button.dart';
import 'package:to_do_task/home/widgets/empty_state.dart';
import 'package:to_do_task/home/widgets/focus_timer.dart';

/// Focus mode: pick one of today's tasks and work on it with a timer.
class FocusPage extends StatelessWidget {
  const FocusPage({super.key, required this.onEdit});

  /// Opens the task editor (from the home page).
  final ValueChanged<Task> onEdit;

  static Route<void> route(
    AddTaskCubit cubit, {
    required ValueChanged<Task> onEdit,
  }) =>
      PageRouteBuilder(
        settings: const RouteSettings(name: 'focus'),
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, __, ___) => BlocProvider.value(
          value: cubit,
          child: FocusPage(onEdit: onEdit),
        ),
        // Slides up from the bottom, like a deck being dealt.
        transitionsBuilder: (_, a, __, child) {
          final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.08), end: Offset.zero)
                  .animate(curved),
              child: child,
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;

    return BlocBuilder<AddTaskCubit, AddTaskState>(
      builder: (context, _) {
        final cubit = context.read<AddTaskCubit>();
        final tasks = cubit.todayTasks;

        return Scaffold(
          body: SafeArea(
            child: MaxWidthBox(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleButton(
                          icon: CupertinoIcons.back,
                          onTap: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr.focus,
                                style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              // "Today: 2 sessions · 50 min", or the hint.
                              Builder(builder: (context) {
                                final f = cubit.focusOn(DateTime.now());
                                return AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 300),
                                  child: Text(
                                    f.sessions == 0
                                        ? tr.focusHint
                                        : tr.focusToday(f.sessions, f.minutes),
                                    key: ValueKey(f.sessions),
                                    style: TextStyle(
                                        fontSize: 13, color: p.textSecondary),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                        // "3 tasks left", counts down with a little pop.
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          transitionBuilder: (c, a) =>
                              ScaleTransition(scale: a, child: c),
                          child: tasks.isEmpty
                              ? const SizedBox.shrink()
                              : Container(
                                  key: ValueKey(tasks.length),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: p.primary,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    tr.focusLeft(tasks.length),
                                    style: TextStyle(
                                      color: p.onPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 400),
                        child: tasks.isEmpty
                            ? Center(
                                key: const ValueKey('empty'),
                                child: EmptyState(
                                  title: tr.focusDone,
                                  body: '',
                                  compact: true,
                                  emoji: 'e_party',
                                ),
                              )
                            : FocusTimer(
                                key: const ValueKey('timer'),
                                tasks: tasks,
                                onDone: (t) => checkTask(context, cubit, t, true),
                                onSession: (m, t) =>
                                    cubit.addFocusSession(m, taskId: t?.id),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
