import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';
import 'package:to_do_task/home/models/task_category.dart';
import 'package:to_do_task/home/models/task_model.dart';

/// Backup, restore, export and import.
///
///  * Backup (.taskly): a zip with data.json (tasks, archive, recently
///    deleted, stats, your categories, focus sessions) and every photo,
///    file and voice note. Restore puts it all back on any phone.
///  * Export: JSON, CSV (Excel / Google Sheets) or PDF (to print or send).
///  * Import: a .taskly backup or a Taskly .json export. Tasks you already
///    have are kept; only new ones are added.
class BackupService {
  BackupService(this.cubit);

  final AddTaskCubit cubit;

  static const _categoriesKey = 'custom_categories';
  static const _focusKey = 'focus_log_v1';

  // ── Backup ─────────────────────────────────────────────────
  /// Makes "Taskly-backup-2026-12-17.taskly" in a temporary folder.
  Future<File> createBackup() async {
    final archive = Archive();
    // Same file in many tasks → one copy. Path on phone → name in zip.
    final names = <String, String>{};

    String pack(String path) {
      final known = names[path];
      if (known != null) return known;
      final file = File(path);
      if (!file.existsSync()) return path;
      final name = 'files/${names.length}_${path.split('/').last}';
      final bytes = file.readAsBytesSync();
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
      names[path] = name;
      return name;
    }

    Map<String, dynamic> taskJson(Task t) => _withPaths(t.toJson(), pack);

    final data = {
      'app': 'taskly',
      'version': 1,
      'createdAt': DateTime.now().toIso8601String(),
      'tasks': [for (final t in cubit.tasks) taskJson(t)],
      'archived': [for (final t in cubit.archived) taskJson(t)],
      'trash': [
        for (final e in cubit.trash)
          {'task': taskJson(e.task), 'at': e.at.toIso8601String()},
      ],
      'history': cubit.history,
      'categories': SharedPrefHelper.instance.getString(_categoriesKey),
      'focus': SharedPrefHelper.instance.getString(_focusKey),
    };
    final json = utf8.encode(jsonEncode(data));
    archive.addFile(ArchiveFile('data.json', json.length, json));

    final zip = ZipEncoder().encode(archive);
    final day = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final out = File('${(await getTemporaryDirectory()).path}'
        '/Taskly-backup-$day.taskly');
    await out.writeAsBytes(zip, flush: true);
    return out;
  }

  /// Changes the voice note and attachment paths of a task's json.
  static Map<String, dynamic> _withPaths(
    Map<String, dynamic> json,
    String Function(String) change,
  ) {
    final j = Map<String, dynamic>.from(json);
    if (j['voice'] is Map) {
      final v = Map<String, dynamic>.from(j['voice'] as Map);
      v['path'] = change(v['path'] as String);
      j['voice'] = v;
    }
    if (j['attachments'] is List) {
      j['attachments'] = [
        for (final a in j['attachments'] as List)
          {...Map<String, dynamic>.from(a as Map), 'path': change(a['path'] as String)},
      ];
    }
    return j;
  }

  // ── Restore / import ───────────────────────────────────────
  /// Reads a .taskly backup or a .json export. Returns how many tasks were
  /// added. Throws [FormatException] for other files.
  Future<int> restore(File file) async {
    final bytes = await file.readAsBytes();
    Map<String, dynamic> data;
    final saved = <String, String>{}; // name in zip → new path

    // A zip starts with "PK".
    if (bytes.length > 4 && bytes[0] == 0x50 && bytes[1] == 0x4B) {
      final archive = ZipDecoder().decodeBytes(bytes);
      final dataFile = archive.findFile('data.json');
      if (dataFile == null) throw const FormatException('No data.json');
      data = jsonDecode(utf8.decode(dataFile.content as List<int>))
          as Map<String, dynamic>;
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}'
          '/attachments');
      await dir.create(recursive: true);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      for (final f in archive.files) {
        if (!f.isFile || !f.name.startsWith('files/')) continue;
        final path = '${dir.path}/r${stamp}_${f.name.split('/').last}';
        await File(path).writeAsBytes(f.content as List<int>, flush: true);
        saved[f.name] = path;
      }
    } else {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic> || decoded['tasks'] is! List) {
        throw const FormatException('Not a Taskly file');
      }
      data = decoded;
    }

    return restoreData(data, saved);
  }

  // ── Cloud copy ─────────────────────────────────────────────
  /// Everything as one map, without photos, files and voice notes (they
  /// stay on the phone). Used for the copy in the cloud.
  Map<String, dynamic> cloudData() {
    Map<String, dynamic> taskJson(Task t) =>
        Map<String, dynamic>.from(t.toJson())
          ..remove('voice')
          ..remove('attachments');
    return {
      'app': 'taskly',
      'version': 1,
      'tasks': [for (final t in cubit.tasks) taskJson(t)],
      'archived': [for (final t in cubit.archived) taskJson(t)],
      'trash': [
        for (final e in cubit.trash)
          {'task': taskJson(e.task), 'at': e.at.toIso8601String()},
      ],
      'history': cubit.history,
      'categories': SharedPrefHelper.instance.getString(_categoriesKey),
      'focus': SharedPrefHelper.instance.getString(_focusKey),
    };
  }

  /// Adds the tasks of a backup map (tasks already here are kept).
  /// [saved]: file names in a backup zip → their new paths.
  Future<int> restoreData(
    Map<String, dynamic> data, [
    Map<String, String> saved = const {},
  ]) {
    Task read(Object? j) => Task.fromJson(
        _withPaths(j as Map<String, dynamic>, (p) => saved[p] ?? p));

    // Your own categories (added if missing).
    final cats = data['categories'];
    if (cats is String && cats.isNotEmpty) TaskCategory.mergeJson(cats);

    return cubit.importData(
      tasks: [for (final j in data['tasks'] as List? ?? const []) read(j)],
      archived: [for (final j in data['archived'] as List? ?? const []) read(j)],
      trash: [
        for (final e in data['trash'] as List? ?? const [])
          if (e is Map && e['task'] is Map)
            (
              task: read(e['task']),
              at: DateTime.tryParse('${e['at']}') ?? DateTime.now(),
            ),
      ],
      history: {
        for (final e in (data['history'] as Map? ?? const {}).entries)
          '${e.key}': (e.value as num).toInt(),
      },
      focusJson: data['focus'] as String?,
    );
  }

  // ── Export ─────────────────────────────────────────────────
  Future<File> _temp(String name) async =>
      File('${(await getTemporaryDirectory()).path}/$name');

  String get _day => DateFormat('yyyy-MM-dd').format(DateTime.now());

  /// All tasks as JSON (no photos). Can be imported again.
  Future<File> exportJson() async {
    final f = await _temp('Taskly-$_day.json');
    await f.writeAsString(const JsonEncoder.withIndent('  ').convert({
      'app': 'taskly',
      'version': 1,
      'createdAt': DateTime.now().toIso8601String(),
      'tasks': [for (final t in cubit.tasks) t.toJson()],
    }));
    return f;
  }

  /// A table for Excel / Google Sheets.
  Future<File> exportCsv(AppStrings tr) async {
    String cell(Object? v) {
      final s = '${v ?? ''}';
      return s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
    }

    final date = DateFormat('yyyy-MM-dd HH:mm');
    final rows = <List<Object?>>[
      ['Title', 'Notes', 'Done', 'Due', 'Repeat', 'Priority', 'Category',
        'Checklist', 'Created', 'Completed'],
      for (final t in cubit.tasks)
        [
          t.title,
          t.notes,
          t.isDone ? 'yes' : 'no',
          t.dueDate == null ? '' : date.format(t.dueDate!),
          !t.everyDay
              ? ''
              : t.isMonthly
                  ? 'monthly'
                  : t.isWeekly
                      ? 'weekly ${t.weekdays.join(' ')}'
                      : 'daily',
          t.priority == TaskPriority.none ? '' : t.priority.name,
          TaskCategory.byId(t.categoryId) == null
              ? ''
              : tr.categoryName(t.categoryId!),
          t.subtasks.map((s) => '${s.isDone ? '✓' : '○'} ${s.title}').join(' | '),
          date.format(t.createdAt),
          t.completedAt == null ? '' : date.format(t.completedAt!),
        ],
    ];
    final f = await _temp('Taskly-$_day.csv');
    // BOM: Excel then shows Arabic correctly.
    await f.writeAsString('﻿${rows.map((r) => r.map(cell).join(',')).join('\n')}');
    return f;
  }

  /// A clean list to print or send: open tasks first, then done.
  Future<File> exportPdf(AppStrings tr) async {
    // The phone's own fonts (Arabic too), so the app stays small.
    pw.Font? font(String name) {
      final f = File('/system/fonts/$name');
      return f.existsSync()
          ? pw.Font.ttf(f.readAsBytesSync().buffer.asByteData())
          : null;
    }

    final latin = font('Roboto-Regular.ttf');
    final arabic = font('NotoNaskhArabic-Regular.ttf');
    final theme = pw.ThemeData.withFont(
      base: latin,
      bold: latin,
      fontFallback: [if (arabic != null) arabic],
    );
    final lang = tr.isAr ? 'ar' : 'en';
    final date = DateFormat('d MMM yyyy · ', lang).add_jm();
    final open = cubit.tasks.where((t) => !t.isDone).toList();
    final done = cubit.tasks.where((t) => t.isDone).toList();
    final dir = tr.isAr ? pw.TextDirection.rtl : pw.TextDirection.ltr;

    pw.Widget row(Task t) => pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 6),
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: t.isDone ? PdfColors.grey100 : PdfColors.white,
            border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                width: 12,
                height: 12,
                margin: const pw.EdgeInsets.only(top: 2),
                decoration: pw.BoxDecoration(
                  shape: pw.BoxShape.circle,
                  color: t.isDone ? PdfColors.green : null,
                  border: pw.Border.all(
                      color: t.isDone ? PdfColors.green : PdfColors.grey600),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(t.title,
                        style: pw.TextStyle(
                          fontSize: 12,
                          color: t.isDone ? PdfColors.grey600 : PdfColors.black,
                          decoration:
                              t.isDone ? pw.TextDecoration.lineThrough : null,
                        )),
                    if (t.notes.isNotEmpty)
                      pw.Text(t.notes,
                          style: const pw.TextStyle(
                              fontSize: 9, color: PdfColors.grey700)),
                    for (final s in t.subtasks)
                      pw.Text('${s.isDone ? '✓' : '•'}  ${s.title}',
                          style: const pw.TextStyle(
                              fontSize: 9, color: PdfColors.grey800)),
                  ],
                ),
              ),
              if (t.dueDate != null)
                pw.Text(date.format(t.dueDate!),
                    style: const pw.TextStyle(
                        fontSize: 9, color: PdfColors.grey700)),
            ],
          ),
        );

    pw.Widget title(String s, int n) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 14, bottom: 8),
          child: pw.Text('$s ($n)',
              style: const pw.TextStyle(fontSize: 14, color: PdfColors.grey800)),
        );

    final doc = pw.Document(theme: theme, title: 'Taskly');
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: dir,
      margin: const pw.EdgeInsets.all(32),
      header: (_) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('Taskly',
              style: const pw.TextStyle(fontSize: 22, color: PdfColors.black)),
          pw.Text(DateFormat('EEEE, d MMMM yyyy', lang).format(DateTime.now()),
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
        ],
      ),
      footer: (c) => pw.Align(
        alignment: pw.Alignment.center,
        child: pw.Text('${c.pageNumber} / ${c.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
      ),
      build: (_) => [
        if (open.isNotEmpty) title(tr.stillOpen, open.length),
        for (final t in open) row(t),
        if (done.isNotEmpty) title(tr.completed, done.length),
        for (final t in done) row(t),
      ],
    ));
    final f = await _temp('Taskly-$_day.pdf');
    await f.writeAsBytes(await doc.save(), flush: true);
    return f;
  }
}
