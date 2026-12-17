import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';
import 'package:to_do_task/home/models/task_model.dart';
import 'package:to_do_task/home/widgets/app_snack_bar.dart';

/// The task as easy-to-read text, for WhatsApp, Telegram, email...
/// Dates are written in full ("Tue 16 Dec 2026"), not "Today", because the
/// other person may read it on another day.
String taskShareText(AppStrings tr, String locale, Task task) {
  final b = StringBuffer('${task.isDone ? '✅' : '📝'} ${task.title}');
  final time = DateFormat.jm(locale);

  final due = task.dueDate;
  if (task.everyDay && due != null) {
    b.write('\n🔁 ${tr.everyDay} · ${time.format(due)}');
  } else if (due != null) {
    final day = DateFormat('EEE d MMM yyyy', locale).format(due);
    b.write('\n📅 $day · ${time.format(due)}');
  }
  final priority = switch (task.priority) {
    TaskPriority.high => '🔴 ${tr.priority}: ${tr.priorityHigh}',
    TaskPriority.medium => '🟠 ${tr.priority}: ${tr.priorityMedium}',
    TaskPriority.low => '🔵 ${tr.priority}: ${tr.priorityLow}',
    TaskPriority.none => null,
  };
  if (priority != null) b.write('\n$priority');
  if (task.categoryId != null) {
    b.write('\n🏷️ ${tr.categoryName(task.categoryId!)}');
  }
  final a = task.action;
  if (a != null && a.kind != TaskActionKind.app) {
    final icon = switch (a.kind) {
      TaskActionKind.call => '📞',
      TaskActionKind.whatsapp => '💬',
      _ => '🔗',
    };
    final name = a.label.trim().isEmpty ? '' : '${a.label.trim()}: ';
    b.write('\n$icon $name${a.value}');
  }
  if (task.notes.trim().isNotEmpty) {
    b.write('\n\n${task.notes.trim()}');
  }
  if (task.subtasks.isNotEmpty) {
    b.write(
        '\n\n${tr.checklist} (${task.subtasksDone}/${task.subtasks.length})');
    for (final s in task.subtasks) {
      b.write('\n${s.isDone ? '☑' : '☐'} ${s.title}');
    }
  }
  b.write('\n\n— ${tr.sharedFromTaskly}');
  return b.toString();
}

/// The right type for each file, so apps like WhatsApp accept it.
String? _mime(String path) {
  final ext = path.split('.').last.toLowerCase();
  return switch (ext) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'gif' => 'image/gif',
    'webp' => 'image/webp',
    'heic' => 'image/heic',
    'mp4' || 'm4v' => 'video/mp4',
    'mov' => 'video/quicktime',
    '3gp' => 'video/3gpp',
    'm4a' => 'audio/mp4',
    'aac' => 'audio/aac',
    'mp3' => 'audio/mpeg',
    'pdf' => 'application/pdf',
    _ => null,
  };
}

/// Shares files (and optional text) with the phone's share menu.
/// Returns true when sent, false when closed without sending,
/// null when sharing failed.
Future<bool?> shareFiles(
  BuildContext context, {
  required List<String> paths,
  String? text,
  String? subject,
}) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box != null && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
  final files = [
    for (final p in paths)
      if (File(p).existsSync()) XFile(p, mimeType: _mime(p)),
  ];
  try {
    final r = await SharePlus.instance.share(ShareParams(
      text: text,
      subject: subject,
      files: files.isEmpty ? null : files,
      sharePositionOrigin: origin,
    ));
    return r.status != ShareResultStatus.dismissed;
  } catch (e) {
    debugPrint('share failed: $e');
    return null;
  }
}

enum _Part { text, photos, voice }

/// Opens the phone's share menu with the task. When the task has photos or
/// a voice note, it first asks what to send: tick one or more of
/// Text, Photos and Voice, then press Share.
Future<void> shareTask(BuildContext context, Task task) async {
  final tr = context.tr;
  final locale = Localizations.localeOf(context).languageCode;
  final text = taskShareText(tr, locale, task);

  final media = [
    for (final a in task.attachments)
      if (File(a.path).existsSync()) a.path,
  ];
  final voice = task.voice != null && File(task.voice!.path).existsSync()
      ? task.voice!.path
      : null;

  var parts = {_Part.text};
  if (media.isNotEmpty || voice != null) {
    final picked = await showAppSheet<Set<_Part>>(
      context,
      builder: (_) => SheetSurface(
        child: _ShareChoices(mediaCount: media.length, hasVoice: voice != null),
      ),
    );
    if (picked == null || picked.isEmpty || !context.mounted) return;
    parts = picked;
  }

  // With a voice note, apps like WhatsApp keep only the text and drop the
  // files. So the voice goes with the photos only, and the text (if ticked)
  // is copied, ready to paste in the same chat.
  final withVoice = parts.contains(_Part.voice) && voice != null;
  if (withVoice && parts.contains(_Part.text)) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) showAppSnackBar(context, tr.shareTextCopied);
  }
  if (!context.mounted) return;

  final paths = [
    if (parts.contains(_Part.photos)) ...media,
    if (parts.contains(_Part.voice) && voice != null) voice,
  ];
  final ok = await shareFiles(
    context,
    paths: paths,
    text: parts.contains(_Part.text) && !withVoice ? text : null,
    subject: task.title,
  );
  if (ok != null || !context.mounted) return;
  // The files may be the problem: try again with the text only.
  if (paths.isNotEmpty &&
      await shareFiles(context, paths: const [], text: text) != null) {
    return;
  }
  if (context.mounted) showAppSnackBar(context, tr.shareFailed);
}

class _ShareChoices extends StatefulWidget {
  const _ShareChoices({required this.mediaCount, required this.hasVoice});

  final int mediaCount;
  final bool hasVoice;

  @override
  State<_ShareChoices> createState() => _ShareChoicesState();
}

class _ShareChoicesState extends State<_ShareChoices> {
  // Start with everything the task has ticked.
  late final Set<_Part> _on = {
    _Part.text,
    if (widget.mediaCount > 0) _Part.photos,
    if (widget.hasVoice) _Part.voice,
  };

  void _toggle(_Part part) {
    HapticFeedback.selectionClick();
    setState(() => _on.contains(part) ? _on.remove(part) : _on.add(part));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final items = [
      (
        _Part.text,
        CupertinoIcons.text_alignleft,
        const Color(0xFF34C759),
        tr.shareTextOnly,
        tr.shareTextOnlySub,
      ),
      if (widget.mediaCount > 0)
        (
          _Part.photos,
          CupertinoIcons.photo_on_rectangle,
          const Color(0xFF0A84FF),
          tr.sharePhotos,
          tr.sharePhotosCount(widget.mediaCount),
        ),
      if (widget.hasVoice)
        (
          _Part.voice,
          CupertinoIcons.mic_fill,
          const Color(0xFFFF375F),
          tr.shareVoiceOnly,
          '🎤',
        ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: tr.shareWhat,
          icon: CupertinoIcons.share,
          subtitle: tr.shareWhatHint,
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < items.length; i++)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 260 + i * 70),
            curve: Curves.easeOutCubic,
            builder: (_, v, child) => Opacity(
              opacity: v,
              child: Transform.translate(
                  offset: Offset(0, (1 - v) * 18), child: child),
            ),
            child: _ChoiceRow(
              icon: items[i].$2,
              color: items[i].$3,
              title: items[i].$4,
              subtitle: items[i].$5,
              selected: _on.contains(items[i].$1),
              onTap: () => _toggle(items[i].$1),
            ),
          ),
        const SizedBox(height: 6),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: _on.isEmpty ? 0.4 : 1,
          child: Material(
            color: p.primary,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _on.isEmpty
                  ? null
                  : () {
                      HapticFeedback.mediumImpact();
                      Navigator.pop(context, Set<_Part>.of(_on));
                    },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(CupertinoIcons.share, size: 18, color: p.onPrimary),
                    const SizedBox(width: 8),
                    Text(tr.share,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: p.onPrimary)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title, subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.12) : p.chip,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color.withValues(alpha: 0.8) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: color, size: 21),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: p.textPrimary)),
                        const SizedBox(height: 2),
                        Text(subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12.5, color: p.textSecondary)),
                      ],
                    ),
                  ),
                  // Round check: filled when picked.
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? color : Colors.transparent,
                      border: Border.all(
                          color: selected ? color : p.textHint, width: 2),
                    ),
                    child: selected
                        ? const Icon(Icons.check,
                            size: 16, color: Colors.white)
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
