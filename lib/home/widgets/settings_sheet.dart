import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/core/holidays/holidays.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:flutter/foundation.dart';
import 'package:to_do_task/core/home_widget/app_home_widget.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';
import 'package:to_do_task/core/settings/settings_cubit.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/signature.dart';
import 'package:to_do_task/home/pages/archive_page.dart';
import 'package:to_do_task/home/pages/stats_page.dart';
import 'package:to_do_task/home/widgets/app_icon_sheet.dart';
import 'package:to_do_task/home/widgets/app_lock_sheet.dart';
import 'package:to_do_task/home/widgets/backup_sheet.dart';
import 'package:to_do_task/home/widgets/cloud_sheet.dart';
import 'package:to_do_task/home/widgets/update_sheet.dart';
import 'package:to_do_task/home/widgets/text_size_sheet.dart';
import 'package:to_do_task/home/widgets/feedback_sheet.dart';
import 'package:to_do_task/home/widgets/goal_sheet.dart';

/// Theme (System / Light / Dark) and language (English / العربية).
Future<void> showSettingsSheet(BuildContext context, {AddTaskCubit? tasks}) {
  AppFirebase.instance.screen('settings');
  return showAppSheet<void>(
    context,
    builder: (_) => _SettingsSheet(tasks: tasks),
  );
}

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet({this.tasks});

  /// For the Reminders switch.
  final AddTaskCubit? tasks;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, s) {
        final p = context.palette;
        final tr = context.tr;
        final cubit = context.read<SettingsCubit>();

        // Section title with a small 3D picture in a soft tile.
        Widget label(String t, String image) => Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 10),
              child: Row(
                children: [
                  _IconTile(image: image),
                  const SizedBox(width: 12),
                  Text(
                    t,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            );

        return SheetSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SheetHeader(title: tr.settings, icon: CupertinoIcons.gear_alt),
              label(tr.yourName, 's_name'),
              TextFormField(
                initialValue: s.userName,
                maxLength: 24,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onChanged: (v) {
                  if (v.trim().isNotEmpty) cubit.setUserName(v);
                },
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: tr.nameHint,
                  hintStyle: TextStyle(color: p.textHint),
                  prefixIcon: Icon(CupertinoIcons.person,
                      size: 18, color: p.textSecondary),
                  filled: true,
                  fillColor: p.chip,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              label(tr.theme, 's_theme'),
              _Segmented(
                options: [
                  (CupertinoIcons.device_phone_portrait, tr.system),
                  (CupertinoIcons.sun_max, tr.light),
                  (CupertinoIcons.moon, tr.dark),
                ],
                selected: switch (s.themeMode) {
                  ThemeMode.system => 0,
                  ThemeMode.light => 1,
                  ThemeMode.dark => 2,
                },
                onSelect: (i) => cubit.setThemeMode(
                  [ThemeMode.system, ThemeMode.light, ThemeMode.dark][i],
                ),
              ),
              label(tr.language, 's_lang'),
              _Segmented(
                options: const [
                  (CupertinoIcons.textformat, 'English'),
                  (CupertinoIcons.textformat_alt, 'العربية'),
                ],
                selected: s.isArabic ? 1 : 0,
                onSelect: (i) {
                  cubit.setLanguage(i == 1 ? 'ar' : 'en');
                  // Holiday notifications in the new language.
                  Holidays.instance.scheduleReminders(ar: i == 1);
                },
              ),
              if (tasks != null) ...[
                const SizedBox(height: 20),
                _ReminderRow(tasks: tasks!),
                const SizedBox(height: 10),
                const _HolidayRow(),
              ],
              if (tasks != null) ...[
                const SizedBox(height: 24),
                Text(
                  tr.tools,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                ToolGrid(tasks: tasks!),
              ],
              if (defaultTargetPlatform == TargetPlatform.android) ...[
                label(tr.homeWidget, 's_widget'),
                const _WidgetCard(),
              ],
              const SizedBox(height: 28),
              const Center(child: DeveloperSignature()),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final List<(IconData, String)> options;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.chip,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelect(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: i == selected ? p.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  // Shrinks the label on narrow screens instead of overflowing.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          options[i].$1,
                          size: 16,
                          color: i == selected ? p.onPrimary : p.textPrimary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          options[i].$2,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: i == selected ? p.onPrimary : p.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Add to home screen": a small preview of the widget's colored rows and
/// a button that asks the phone to place the widget.
class _WidgetCard extends StatefulWidget {
  const _WidgetCard();

  @override
  State<_WidgetCard> createState() => _WidgetCardState();
}

class _WidgetCardState extends State<_WidgetCard> {
  late final Future<bool> _canPin = AppHomeWidget.instance.canPin();

  static const _cards = [
    (Color(0xFFFFE3E1), Color(0xFF4A2B2E)),
    (Color(0xFFDDEBFF), Color(0xFF24344D)),
    (Color(0xFFE2F4DF), Color(0xFF26402C)),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.chip,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // Mini widget preview.
              Container(
                width: 92,
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    for (final c in _cards)
                      Container(
                        height: 14,
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: dark ? c.$2 : c.$1,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: p.textHint, width: 1.2),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Container(height: 3, color: p.textHint),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  tr.addWidgetHint,
                  style: TextStyle(fontSize: 13, color: p.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FutureBuilder<bool>(
            future: _canPin,
            builder: (context, snap) {
              if (snap.data == false) {
                // The launcher can't add it for us: explain how.
                return Text(
                  tr.addWidgetManual,
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                );
              }
              return FilledButton.icon(
                onPressed:
                    snap.data == true ? AppHomeWidget.instance.pin : null,
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: p.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(CupertinoIcons.square_grid_2x2, size: 18),
                label: Text(
                  tr.addWidget,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 3D picture in a rounded tile (like an app icon).
class _IconTile extends StatelessWidget {
  const _IconTile({required this.image});

  final String image;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: context.palette.chip,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Image.asset('assets/emoji/$image.png', cacheWidth: 96),
    );
  }
}

/// "Reminders" with an on/off switch (native look on iPhone and Android).
class _ReminderRow extends StatefulWidget {
  const _ReminderRow({required this.tasks});

  final AddTaskCubit tasks;

  @override
  State<_ReminderRow> createState() => _ReminderRowState();
}

class _ReminderRowState extends State<_ReminderRow> {
  late bool _on = widget.tasks.remindersOn;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: p.chip,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Image.asset('assets/emoji/s_alarm.png', cacheWidth: 96),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr.reminders,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  tr.remindersHint,
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: _on,
            activeTrackColor: const Color(0xFF6FA8F5),
            onChanged: (v) {
              setState(() => _on = v);
              widget.tasks.setRemindersOn(v);
            },
          ),
        ],
      ),
    );
  }
}

/// Holiday reminders on/off. Tapping the moon previews the festive look
/// (Ramadan → Eid al-Fitr → Eid al-Adha → New Year → normal).
class _HolidayRow extends StatefulWidget {
  const _HolidayRow();

  @override
  State<_HolidayRow> createState() => _HolidayRowState();
}

class _HolidayRowState extends State<_HolidayRow> {
  late bool _on = Holidays.instance.remindersOn;

  void _nextPreview() {
    HapticFeedback.selectionClick();
    final h = Holidays.instance;
    const order = [null, ...Season.values];
    final i = order.indexOf(h.preview);
    setState(() => h.preview = order[(i + 1) % order.length]);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final preview = Holidays.instance.preview;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: p.chip,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _nextPreview,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: preview == null ? p.surface : const Color(0xFFFFE8A3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: Text(
                  preview?.emoji ?? '🌙',
                  key: ValueKey(preview),
                  style: const TextStyle(fontSize: 22),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr.holidayReminders,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  preview == null
                      ? tr.holidayRemindersHint
                      : tr.seasonGreeting(preview, ''),
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: _on,
            activeTrackColor: const Color(0xFF6FA8F5),
            onChanged: (v) {
              setState(() => _on = v);
              Holidays.instance.setRemindersOn(v, ar: tr.isAr);
            },
          ),
        ],
      ),
    );
  }
}

/// One button of the Tools grid: a 3D picture and a name.
typedef ToolItem = ({String image, String label, VoidCallback onTap});

/// Archive, review, backup… two per row, popping in one by one.
class ToolGrid extends StatelessWidget {
  const ToolGrid({super.key, required this.tasks});

  final AddTaskCubit tasks;

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    // Opens a page from the settings sheet (the sheet closes first).
    void open(Route<void> Function() route) {
      final nav = Navigator.of(context);
      nav.pop();
      nav.push(route());
    }

    final items = <ToolItem>[
      (
        image: 't_feedback',
        label: tr.fbTitle,
        onTap: () {
          Navigator.pop(context);
          showFeedbackSheet(context);
        },
      ),
      (
        image: '📊',
        label: tr.statistics,
        onTap: () => open(() => StatsPage.route(tasks)),
      ),
      (
        image: 't_goal',
        label: tasks.dailyGoal == 0
            ? tr.dailyGoal
            : '${tr.dailyGoal} · ${tasks.dailyGoal}',
        onTap: () {
          Navigator.pop(context);
          showGoalSheet(context, tasks);
        },
      ),
      (
        image: 't_archive',
        label: tr.archiveTitle,
        onTap: () => open(() => ArchivePage.route(tasks)),
      ),
      (
        image: 't_lock',
        label: tr.lockSheetTitle,
        onTap: () {
          Navigator.pop(context);
          showAppLockSheet(context);
        },
      ),
      (
        image: 't_icon',
        label: tr.iconTitle,
        onTap: () {
          Navigator.pop(context);
          showAppIconSheet(context);
        },
      ),
      (
        image: 't_text',
        label: tr.textSizeTitle,
        onTap: () {
          Navigator.pop(context);
          showTextSizeSheet(context);
        },
      ),
      (
        image: 't_backup',
        label: tr.backupTitle,
        onTap: () {
          Navigator.pop(context);
          showBackupSheet(context, tasks);
        },
      ),
      (
        image: 't_cloud',
        label: tr.cloudTitle,
        onTap: () {
          Navigator.pop(context);
          showCloudSheet(context);
        },
      ),
      (
        image: 't_update',
        label: tr.updTitle,
        onTap: () {
          Navigator.pop(context);
          showUpdateSheet(context, checkNow: true);
        },
      ),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.2,
      children: [
        for (final (i, it) in items.indexed)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 300 + i * 60),
            curve: Curves.easeOutBack,
            builder: (_, v, c) => Transform.scale(
              scale: 0.85 + 0.15 * v,
              child: Opacity(opacity: v.clamp(0, 1), child: c),
            ),
            child: _ToolTile(item: it),
          ),
      ],
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({required this.item});

  final ToolItem item;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.chip,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  // 't_…' = a 3D picture in assets/emoji; else an emoji.
                  if (item.image.startsWith('t_'))
                    Image.asset('assets/emoji/${item.image}.png',
                        width: 32, height: 32, cacheWidth: 96)
                  else
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: Center(
                          child: Text(item.image,
                              style: const TextStyle(fontSize: 25))),
                    ),
                  if (item.image == 't_update')
                    const PositionedDirectional(
                        top: -3, end: -3, child: UpdateDot(size: 11)),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
