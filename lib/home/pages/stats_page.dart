import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/layout/responsive.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';
import 'package:to_do_task/home/models/task_category.dart';
import 'package:to_do_task/home/widgets/circle_button.dart';

/// Streaks, 7-day chart, totals and per-category progress.
class StatsPage extends StatelessWidget {
  const StatsPage({super.key});

  static Route<void> route(AddTaskCubit cubit) => MaterialPageRoute(
        settings: const RouteSettings(name: 'stats'),
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: const StatsPage(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AddTaskCubit, AddTaskState>(
      builder: (context, _) {
        final cubit = context.read<AddTaskCubit>();
        final p = context.palette;
        final tr = context.tr;
        final total = cubit.tasks.length;
        final done = cubit.doneCount;
        final rate = total == 0 ? 0 : (done / total * 100).round();

        return Scaffold(
          body: SafeArea(
            child: MaxWidthBox(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Row(
                    children: [
                      CircleButton(
                        icon: Directionality.of(context) == TextDirection.rtl
                            ? CupertinoIcons.chevron_right
                            : CupertinoIcons.chevron_left,
                        onTap: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          tr.statistics,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _StreakCard(
                    current: cubit.currentStreak,
                    best: cubit.bestStreak,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _SmallStat(
                        value: '${cubit.completedAllTime}',
                        label: tr.completedTotal,
                      ),
                      const SizedBox(width: 12),
                      _SmallStat(value: '${total - done}', label: tr.openNow),
                      const SizedBox(width: 12),
                      _SmallStat(value: '$rate%', label: tr.completionRate),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _Card(
                    title: tr.last7Days,
                    child: _WeekChart(days: cubit.last7Days),
                  ),
                  const SizedBox(height: 14),
                  _Card(
                    title: tr.byCategory,
                    child: _CategoryBreakdown(cubit: cubit),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: p.shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.current, required this.best});

  final int current;
  final int best;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final dim = p.onPrimary.withValues(alpha: 0.65);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: p.primary,
        borderRadius: BorderRadius.circular(24),
        boxShadow: p.shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🔥', style: TextStyle(fontSize: 40)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr.currentStreak, style: TextStyle(color: dim)),
                    TweenAnimationBuilder<int>(
                      tween: IntTween(begin: 0, end: current),
                      duration: const Duration(milliseconds: 700),
                      builder: (_, v, __) => FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          tr.days(v),
                          style: TextStyle(
                            color: p.onPrimary,
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(tr.bestStreak, style: TextStyle(color: dim)),
                      Text(
                        tr.days(best),
                        style: TextStyle(
                          color: p.onPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(tr.streakHint, style: TextStyle(color: dim, fontSize: 12)),
        ],
      ),
    );
  }
}

class _SmallStat extends StatelessWidget {
  const _SmallStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: p.shadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: p.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.days});

  final List<({DateTime day, int count})> days;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final locale = Localizations.localeOf(context).languageCode;
    final maxCount = days.fold<int>(1, (m, d) => d.count > m ? d.count : m);
    const barMax = 110.0;

    return SizedBox(
      height: barMax + 46,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < days.length; i++)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    days[i].count > 0 ? '${days[i].count}' : '',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TweenAnimationBuilder<double>(
                    tween: Tween(
                      begin: 0,
                      end: days[i].count / maxCount * barMax,
                    ),
                    duration: Duration(milliseconds: 500 + i * 60),
                    curve: Curves.easeOutCubic,
                    builder: (_, h, __) => Container(
                      width: 22,
                      height: h < 6 ? 6 : h,
                      decoration: BoxDecoration(
                        // Today is solid, other days lighter.
                        color: i == days.length - 1
                            ? p.primary
                            : (days[i].count > 0
                                ? p.primary.withValues(alpha: 0.45)
                                : p.chip),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    DateFormat.E(locale).format(days[i].day),
                    style: TextStyle(fontSize: 11, color: p.textSecondary),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryBreakdown extends StatelessWidget {
  const _CategoryBreakdown({required this.cubit});

  final AddTaskCubit cubit;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final rows = <(IconData, Color, String, int, int)>[];
    for (final c in TaskCategory.all) {
      final ts = cubit.tasks.where((t) => t.categoryId == c.id);
      if (ts.isEmpty) continue;
      rows.add((
        c.icon,
        c.color,
        tr.categoryName(c.id),
        ts.where((t) => t.isDone).length,
        ts.length,
      ));
    }
    final none = cubit.tasks.where((t) => t.categoryId == null);
    if (none.isNotEmpty) {
      rows.add((
        CupertinoIcons.circle,
        p.textSecondary,
        tr.uncategorized,
        none.where((t) => t.isDone).length,
        none.length,
      ));
    }
    if (rows.isEmpty) {
      return Text(tr.noTasks, style: TextStyle(color: p.textSecondary));
    }

    return Column(
      children: [
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: r.$2.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(r.$1, size: 16, color: r.$2),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              r.$3,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            '${r.$4} / ${r.$5}',
                            style: TextStyle(
                              fontSize: 12,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: r.$4 / r.$5,
                          minHeight: 6,
                          backgroundColor: p.chip,
                          color: r.$2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
