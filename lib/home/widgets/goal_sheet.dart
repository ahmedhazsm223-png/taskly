import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';

/// "Daily goal": a big number with − / + and quick choices.
Future<void> showGoalSheet(BuildContext context, AddTaskCubit cubit) {
  AppFirebase.instance.screen('goal');
  return showAppSheet<void>(context, builder: (_) => _GoalSheet(cubit: cubit));
}

class _GoalSheet extends StatefulWidget {
  const _GoalSheet({required this.cubit});

  final AddTaskCubit cubit;

  @override
  State<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<_GoalSheet> {
  late int goal = widget.cubit.dailyGoal == 0 ? 5 : widget.cubit.dailyGoal;

  void _set(int v) {
    HapticFeedback.selectionClick();
    setState(() => goal = v.clamp(1, 50));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    return SheetSurface(
      footer: Row(
        children: [
          if (widget.cubit.dailyGoal != 0) ...[
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  widget.cubit.setDailyGoal(0);
                  Navigator.pop(context);
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.textPrimary,
                  side: BorderSide(color: p.border),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: const StadiumBorder(),
                ),
                child: Text(tr.goalOff),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: () {
                HapticFeedback.mediumImpact();
                widget.cubit.setDailyGoal(goal);
                Navigator.pop(context);
              },
              style: FilledButton.styleFrom(
                backgroundColor: p.primary,
                foregroundColor: p.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: const StadiumBorder(),
              ),
              child: Text(tr.save,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
      child: Column(
        children: [
          SheetHeader(
            title: tr.dailyGoal,
            icon: CupertinoIcons.scope,
            subtitle: tr.dailyGoalHint,
          ),
          const SizedBox(height: 24),
          Image.asset('assets/emoji/t_goal.png',
              width: 72, height: 72, cacheWidth: 200),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _Round(icon: CupertinoIcons.minus, onTap: () => _set(goal - 1)),
              SizedBox(
                width: 120,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (c, a) => ScaleTransition(
                    scale: Tween(begin: 0.6, end: 1.0).animate(a),
                    child: FadeTransition(opacity: a, child: c),
                  ),
                  child: Text(
                    '$goal',
                    key: ValueKey(goal),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 64,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -2,
                    ),
                  ),
                ),
              ),
              _Round(icon: CupertinoIcons.plus, onTap: () => _set(goal + 1)),
            ],
          ),
          Text(tr.goalTasks(goal),
              style: TextStyle(color: p.textSecondary, fontSize: 14)),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            children: [
              for (final n in const [3, 5, 8, 10])
                ChoiceChip(
                  label: Text('$n'),
                  selected: goal == n,
                  onSelected: (_) => _set(n),
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    color: goal == n ? p.onPrimary : p.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  selectedColor: p.primary,
                  backgroundColor: p.chip,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _Round extends StatelessWidget {
  const _Round({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.chip,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 52,
          height: 52,
          child: Icon(icon, color: p.textPrimary),
        ),
      ),
    );
  }
}
