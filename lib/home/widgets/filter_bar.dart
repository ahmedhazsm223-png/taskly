import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';

/// Pill tabs: All / Active / Done, then "Clear completed".
/// (Categories are the big cards above, not tabs here.)
class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.cubit, required this.onClear});

  final AddTaskCubit cubit;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final done = cubit.doneCount;
    final counts = {
      TaskFilter.all: cubit.tasks.length,
      TaskFilter.active: cubit.tasks.length - done,
      TaskFilter.done: done,
    };
    final labels = {
      TaskFilter.all: tr.all,
      TaskFilter.active: tr.active,
      TaskFilter.done: tr.done,
    };

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        children: [
          // Sort: shows the order in use (just an icon for "My order").
          _Pill(
            label: cubit.sort == TaskSort.manual ? '' : sortName(tr, cubit.sort),
            icon: CupertinoIcons.arrow_up_arrow_down,
            iconColor: p.textPrimary,
            selected: cubit.sort != TaskSort.manual,
            onTap: () => showSortSheet(context, cubit),
          ),
          for (final f in TaskFilter.values)
            _Pill(
              label: '${labels[f]}  ${counts[f]}',
              selected: cubit.filter == f,
              onTap: () => cubit.setFilter(f),
            ),
          if (done > 0)
            _Pill(
              label: tr.clearCompleted,
              icon: CupertinoIcons.trash,
              iconColor: p.danger,
              selected: false,
              outlined: true,
              onTap: onClear,
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
    this.outlined = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = selected ? p.onPrimary : p.textPrimary;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: GestureDetector(
        onTap: () {
          FocusManager.instance.primaryFocus?.unfocus();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: outlined
                ? Colors.transparent
                : (selected ? p.primary : p.surface),
            borderRadius: BorderRadius.circular(20),
            border: outlined ? Border.all(color: p.border) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: selected ? fg : iconColor),
                if (label.isNotEmpty) const SizedBox(width: 6),
              ],
              if (label.isNotEmpty) Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String sortName(AppStrings tr, TaskSort s) => switch (s) {
      TaskSort.manual => tr.sortManual,
      TaskSort.time => tr.sortTime,
      TaskSort.priority => tr.sortPriority,
      TaskSort.newest => tr.sortNewest,
    };

/// "Sort by" sheet: My order / Time / Priority / Newest.
Future<void> showSortSheet(BuildContext context, AddTaskCubit cubit) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showAppSheet<void>(
    context,
    builder: (ctx) {
      final p = ctx.palette;
      final tr = ctx.tr;
      final items = [
        (TaskSort.manual, CupertinoIcons.hand_draw, tr.sortManualHint),
        (TaskSort.time, CupertinoIcons.clock, tr.sortTimeHint),
        (TaskSort.priority, CupertinoIcons.flag_fill, tr.sortPriorityHint),
        (TaskSort.newest, CupertinoIcons.sparkles, tr.sortNewestHint),
      ];
      return SheetSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(
              title: tr.sortBy,
              icon: CupertinoIcons.arrow_up_arrow_down,
            ),
            const SizedBox(height: 16),
            for (final (i, item) in items.indexed)
              // Each row slides in a little after the one above.
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 300 + i * 70),
                curve: Curves.easeOutCubic,
                builder: (_, v, child) => Opacity(
                  opacity: v,
                  child: Transform.translate(
                    offset: Offset(0, 16 * (1 - v)),
                    child: child,
                  ),
                ),
                child: _SortRow(
                  icon: item.$2,
                  title: sortName(tr, item.$1),
                  hint: item.$3,
                  selected: cubit.sort == item.$1,
                  onTap: () {
                    cubit.setSort(item.$1);
                    Navigator.pop(ctx);
                  },
                  palette: p,
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _SortRow extends StatelessWidget {
  const _SortRow({
    required this.icon,
    required this.title,
    required this.hint,
    required this.selected,
    required this.onTap,
    required this.palette,
  });

  final IconData icon;
  final String title;
  final String hint;
  final bool selected;
  final VoidCallback onTap;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? p.primary : p.chip,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: selected
                      ? p.onPrimary.withValues(alpha: 0.12)
                      : p.surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: selected ? p.onPrimary : p.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: selected ? p.onPrimary : p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      style: TextStyle(
                        fontSize: 12,
                        color: selected
                            ? p.onPrimary.withValues(alpha: 0.7)
                            : p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(CupertinoIcons.checkmark_alt, color: p.onPrimary),
            ],
          ),
        ),
      ),
    );
  }
}
