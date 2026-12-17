import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/home/models/task_model.dart';
import 'package:to_do_task/home/widgets/share_task.dart';

void main() {
  setUpAll(() => initializeDateFormatting());

  final task = Task.fromJson({
    'id': '1',
    'title': 'Plan the trip',
    'createdAt': DateTime(2026, 12, 13).toIso8601String(),
    'isDone': false,
    'colorIndex': 1,
    'categoryId': 'work',
    'dueDate': DateTime(2026, 12, 16, 15).toIso8601String(),
    'notes': 'Bring passports',
    'subtasks': const [
      {'id': 'a', 'title': 'Book hotel', 'isDone': true},
      {'id': 'b', 'title': 'Buy tickets', 'isDone': false},
    ],
  });

  test('English share text', () {
    final text = taskShareText(const AppStrings(false), 'en', task);
    // ignore: avoid_print
    print(text);
    expect(text, contains('📝 Plan the trip'));
    // intl puts a narrow no-break space before "PM".
    expect(text, matches(RegExp(r'📅 Wed 16 Dec 2026 · 3:00\sPM')));
    expect(text, contains('passports\n\nChecklist'));
    expect(text, contains('🏷️ Work'));
    expect(text, contains('Bring passports'));
    expect(text, contains('Checklist (1/2)'));
    expect(text, contains('☑ Book hotel'));
    expect(text, contains('☐ Buy tickets'));
    expect(text, endsWith('— Shared from Taskly'));
  });

  test('Arabic share text', () {
    final text = taskShareText(const AppStrings(true), 'ar', task);
    // ignore: avoid_print
    print(text);
    expect(text, contains('تمت المشاركة من Taskly'));
    expect(text, contains('قائمة الخطوات (1/2)'));
  });
}
