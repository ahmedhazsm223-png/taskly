import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:to_do_task/core/backup/backup_service.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';

/// Backup & export: move everything to another phone with one file,
/// or export the list as PDF / Excel (CSV) / JSON.
Future<void> showBackupSheet(BuildContext context, AddTaskCubit cubit) {
  AppFirebase.instance.screen('backup');
  FocusManager.instance.primaryFocus?.unfocus();
  return showAppSheet<void>(context, builder: (_) => _BackupSheet(cubit));
}

class _BackupSheet extends StatefulWidget {
  const _BackupSheet(this.cubit);

  final AddTaskCubit cubit;

  @override
  State<_BackupSheet> createState() => _BackupSheetState();
}

class _BackupSheetState extends State<_BackupSheet> {
  late final _service = BackupService(widget.cubit);
  String? _busy; // which row is working
  String? _status;
  bool _ok = true;

  Future<void> _run(String id, Future<String?> Function() job) async {
    if (_busy != null) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = id;
      _status = null;
    });
    try {
      final msg = await job();
      if (!mounted) return;
      setState(() {
        _status = msg;
        _ok = true;
      });
      if (msg != null) HapticFeedback.heavyImpact();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _status = context.tr.backupBadFile;
        _ok = false;
      });
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _share(File f) => SharePlus.instance.share(ShareParams(
        files: [XFile(f.path)],
        sharePositionOrigin: _origin(),
      ));

  Rect? _origin() {
    final box = context.findRenderObject() as RenderBox?;
    return box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;

    final rows = <(String, IconData, Color, String, String, Future<String?> Function())>[
      (
        'backup',
        CupertinoIcons.cloud_upload_fill,
        const Color(0xFF0A84FF),
        tr.backupMake,
        tr.backupMakeHint,
        () async {
          await _share(await _service.createBackup());
          return null;
        },
      ),
      (
        'restore',
        CupertinoIcons.arrow_down_doc_fill,
        const Color(0xFF30D158),
        tr.backupRestore,
        tr.backupRestoreHint,
        () async {
          final r = await FilePicker.pickFiles(type: FileType.any);
          final path = r?.files.single.path;
          if (path == null) return null;
          final n = await _service.restore(File(path));
          return n == 0 ? tr.backupNothingNew : tr.backupAdded(n);
        },
      ),
      (
        'pdf',
        CupertinoIcons.doc_richtext,
        const Color(0xFFFF453A),
        tr.exportPdf,
        tr.exportPdfHint,
        () async {
          await _share(await _service.exportPdf(tr));
          return null;
        },
      ),
      (
        'csv',
        CupertinoIcons.table,
        const Color(0xFF34C759),
        tr.exportCsv,
        tr.exportCsvHint,
        () async {
          await _share(await _service.exportCsv(tr));
          return null;
        },
      ),
      (
        'json',
        CupertinoIcons.chevron_left_slash_chevron_right,
        const Color(0xFFFF9F0A),
        tr.exportJson,
        tr.exportJsonHint,
        () async {
          await _share(await _service.exportJson());
          return null;
        },
      ),
    ];

    Widget row(int i) {
      final (id, icon, color, title, hint, job) = rows[i];
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 350 + i * 70),
        curve: Curves.easeOutCubic,
        builder: (_, v, c) => Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: c),
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: p.chip,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _run(id, job),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(icon, color: color, size: 21),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              style: TextStyle(
                                  color: p.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15)),
                          const SizedBox(height: 2),
                          Text(hint,
                              style: TextStyle(
                                  color: p.textSecondary, fontSize: 12)),
                        ],
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: _busy == id
                          ? SizedBox(
                              key: const ValueKey('busy'),
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: color),
                            )
                          : Icon(CupertinoIcons.chevron_forward,
                              key: const ValueKey('go'),
                              size: 16,
                              color: p.textHint),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget label(String s) => Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 8),
          child: Text(s,
              style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
        );

    return SheetSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetHeader(
            title: tr.backupTitle,
            icon: CupertinoIcons.arrow_2_circlepath,
            subtitle: tr.backupSubtitle,
          ),
          const SizedBox(height: 10),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            child: _status == null
                ? const SizedBox(width: double.infinity)
                : Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (_ok ? const Color(0xFF30D158) : p.danger)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _ok
                              ? CupertinoIcons.checkmark_circle_fill
                              : CupertinoIcons.exclamationmark_circle_fill,
                          color: _ok ? const Color(0xFF30D158) : p.danger,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(_status!,
                              style: TextStyle(
                                  color: p.textPrimary,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
          ),
          label(tr.backupMoveSection),
          row(0),
          row(1),
          label(tr.exportSection),
          row(2),
          row(3),
          row(4),
        ],
      ),
    );
  }
}
