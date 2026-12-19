import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';
import 'package:to_do_task/home/models/task_model.dart';
import 'package:to_do_task/home/widgets/app_snack_bar.dart';
import 'package:to_do_task/home/widgets/circle_button.dart';

/// Two tabs: "Archived" (hidden tasks) and "Recently deleted" (kept 30
/// days). Each task can be restored or deleted for good.
class ArchivePage extends StatefulWidget {
  const ArchivePage({super.key, this.startOnTrash = false});

  final bool startOnTrash;

  static Route<void> route(AddTaskCubit cubit, {bool trash = false}) =>
      PageRouteBuilder(
        settings: RouteSettings(name: trash ? 'trash' : 'archive'),
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, __, ___) => BlocProvider.value(
          value: cubit,
          child: ArchivePage(startOnTrash: trash),
        ),
        transitionsBuilder: (_, a, __, child) {
          final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: c,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.04), end: Offset.zero)
                  .animate(c),
              child: child,
            ),
          );
        },
      );

  @override
  State<ArchivePage> createState() => _ArchivePageState();
}

class _ArchivePageState extends State<ArchivePage> {
  late bool trashTab = widget.startOnTrash;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: BlocBuilder<AddTaskCubit, AddTaskState>(
          builder: (context, _) {
            final cubit = context.read<AddTaskCubit>();
            final items = trashTab
                ? [for (final e in cubit.trash) (task: e.task, at: e.at)]
                : [for (final t in cubit.archived) (task: t, at: null)];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      CircleButton(
                        icon: CupertinoIcons.back,
                        onTap: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr.archiveTitle,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      AnimatedOpacity(
                        opacity: trashTab && cubit.trash.isNotEmpty ? 1 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: TextButton(
                          onPressed: trashTab && cubit.trash.isNotEmpty
                              ? () => _confirmEmpty(cubit)
                              : null,
                          child: Text(tr.emptyTrash,
                              style: TextStyle(color: p.danger)),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: _Tabs(
                    left: '${tr.archivedTab}  ${cubit.archived.length}',
                    right: '${tr.trashTab}  ${cubit.trash.length}',
                    rightSelected: trashTab,
                    onChanged: (v) => setState(() => trashTab = v),
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    child: items.isEmpty
                        ? _Empty(
                            key: ValueKey('empty$trashTab'),
                            image: trashTab ? 't_feedback' : 't_archive',
                            title: trashTab ? tr.noTrash : tr.noArchived,
                            body: trashTab ? tr.noTrashBody : tr.noArchivedBody,
                          )
                        : ListView.builder(
                            key: ValueKey('list$trashTab'),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                            itemCount: items.length,
                            itemBuilder: (_, i) {
                              final it = items[i];
                              return _Appear(
                                index: i,
                                child: _BinCard(
                                  task: it.task,
                                  deletedAt: it.at,
                                  onRestore: () {
                                    HapticFeedback.lightImpact();
                                    trashTab
                                        ? cubit.restoreFromTrash(it.task.id)
                                        : cubit.unarchive(it.task.id);
                                    showAppSnackBar(context, tr.taskRestored);
                                  },
                                  onDelete: () => _confirmDelete(cubit, it.task),
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<bool> _ask(String title) async =>
      await showCupertinoDialog<bool>(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: Text(title),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.tr.cancel),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.tr.deleteForever),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _confirmDelete(AddTaskCubit cubit, Task t) async {
    if (await _ask('${context.tr.deleteForever}: ${t.title}?')) {
      HapticFeedback.mediumImpact();
      cubit.deleteForever(t.id);
    }
  }

  Future<void> _confirmEmpty(AddTaskCubit cubit) async {
    if (await _ask('${context.tr.emptyTrash} (${cubit.trash.length})?')) {
      HapticFeedback.mediumImpact();
      cubit.emptyTrash();
    }
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.left,
    required this.right,
    required this.rightSelected,
    required this.onChanged,
  });

  final String left;
  final String right;
  final bool rightSelected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.chip,
        borderRadius: BorderRadius.circular(23),
      ),
      child: Stack(
        children: [
          // The white pill slides under the chosen tab.
          AnimatedAlign(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: rightSelected
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: p.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final (i, text) in [left, right].indexed)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onChanged(i == 1);
                    },
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        style: TextStyle(
                          color: (i == 1) == rightSelected
                              ? p.onPrimary
                              : p.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          fontFamily:
                              DefaultTextStyle.of(context).style.fontFamily,
                        ),
                        child: Text(text, maxLines: 1),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BinCard extends StatelessWidget {
  const _BinCard({
    required this.task,
    required this.deletedAt,
    required this.onRestore,
    required this.onDelete,
  });

  final Task task;
  final DateTime? deletedAt;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final lang = Localizations.localeOf(context).languageCode;
    final left = deletedAt == null
        ? null
        : AddTaskCubit.trashKeep.inDays -
            DateTime.now().difference(deletedAt!).inDays;
    final sub = deletedAt != null
        ? tr.daysLeft(left!.clamp(0, 30))
        : DateFormat('d MMM yyyy', lang).format(task.createdAt);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: p.shadow,
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: p.accent(task.colorIndex),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    decoration:
                        task.isDone ? TextDecoration.lineThrough : null,
                    decorationColor: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  sub,
                  style: TextStyle(
                    color: left != null && left <= 3
                        ? p.danger
                        : p.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: tr.restore,
            onPressed: onRestore,
            icon: const Icon(CupertinoIcons.arrow_counterclockwise,
                color: Color(0xFF34C759)),
          ),
          IconButton(
            tooltip: tr.deleteForever,
            onPressed: onDelete,
            icon: Icon(CupertinoIcons.trash, color: p.danger),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({
    super.key,
    required this.image,
    required this.title,
    required this.body,
  });

  final String image;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.elasticOut,
              builder: (_, s, c) => Transform.scale(scale: s, child: c),
              child: Image.asset('assets/emoji/$image.png',
                  width: 96, height: 96, cacheWidth: 200),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                color: p.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textSecondary, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

/// Slides each card in a little after the one above.
class _Appear extends StatelessWidget {
  const _Appear({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 300 + (index.clamp(0, 8) * 60)),
        curve: Curves.easeOutCubic,
        builder: (_, v, c) => Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, 20 * (1 - v)), child: c),
        ),
        child: child,
      );
}
