import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:to_do_task/core/settings/settings_cubit.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_theme.dart';
import 'package:to_do_task/home/pages/home_page.dart';

/// Draws the home screen (and the stats / editor / settings screens) on many
/// screen sizes, in English and Arabic, with normal and large text, and fails
/// if anything overflows.
const sizes = <String, Size>{
  'small phone (iPhone SE 1)': Size(320, 568),
  'phone (Pixel)': Size(411, 914),
  'big phone (Pro Max)': Size(430, 932),
  'phone landscape': Size(844, 390),
  'small tablet': Size(744, 1133),
  'tablet landscape': Size(1366, 1024),
};

Map<String, dynamic> task(String id, String title,
        {bool done = false, String? cat, DateTime? due, int? repeat}) =>
    {
      'id': id,
      'title': title,
      'createdAt': DateTime(2026, 12, 13).toIso8601String(),
      'isDone': done,
      'colorIndex': 1,
      'categoryId': cat,
      'dueDate': due?.toIso8601String(),
      'repeatMinutes': repeat,
      'completedAt': done ? DateTime(2026, 12, 13).toIso8601String() : null,
    };

/// Fails with the full error text (which widget overflowed and where).
void check(WidgetTester t, String screen) {
  final ex = t.takeException();
  if (ex == null) return;
  final text = ex is FlutterError ? ex.toStringDeep() : '$ex';
  final where = RegExp(r'file:///[^\s]+lib/[^\s]+').firstMatch(text)?[0];
  fail('$screen: ${text.trim().split('\n').take(3).join(' | ')} at $where');
}

void main() {
  setUpAll(() => initializeDateFormatting());

  for (final lang in ['en', 'ar']) {
    for (final scale in [1.0, 1.4]) {
      for (final e in sizes.entries) {
        testWidgets('${e.key} · $lang · text x$scale', (t) async {
          SharedPreferences.setMockInitialValues({
            'tasks_v2': jsonEncode([
              task('1', 'Finish the quarterly report for the team meeting',
                  cat: 'work', due: DateTime(2026, 12, 13, 10), repeat: 60),
              task('2', 'Buy groceries', cat: 'shopping', done: true),
              task('3', 'Gym', cat: 'health', due: DateTime(2026, 12, 10, 18)),
            ]),
          });
          await SharedPrefHelper.init();
          final problems = <String>[];
          final old = FlutterError.onError;
          FlutterError.onError = (d) {
            final m = RegExp(r'lib/[\w/]+\.dart:\d+')
                .allMatches(d.toString())
                .map((x) => x[0])
                .toSet();
            final msg =
                'OVERFLOW ${d.exceptionAsString().split('\n').first} @ $m';
            debugPrint(msg);
            problems.add(msg);
          };
          addTearDown(() => FlutterError.onError = old);
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = e.value;
          addTearDown(t.view.reset);

          await t.pumpWidget(BlocProvider(
              create: (_) => SettingsCubit(),
              child: MaterialApp(
                theme: AppTheme.light,
                locale: Locale(lang),
                supportedLocales: AppStrings.supportedLocales,
                localizationsDelegates: const [
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: const HomePage(),
              )));
          await t.pump(const Duration(seconds: 1));
          check(t, 'home');

          Future<void> openAndCheck(Finder button, String name) async {
            await t.tap(button.first, warnIfMissed: false);
            await t.pump();
            await t.pump(const Duration(seconds: 1));
            check(t, name);
            final nav = t.state<NavigatorState>(find.byType(Navigator).first);
            nav.pop();
            await t.pump(const Duration(seconds: 1));
          }

          await openAndCheck(find.byIcon(CupertinoIcons.calendar), 'calendar');
          await openAndCheck(find.byIcon(CupertinoIcons.chart_bar), 'stats');
          await openAndCheck(find.byIcon(CupertinoIcons.gear), 'settings');
          await openAndCheck(
              find.byIcon(CupertinoIcons.calendar_badge_plus), 'editor');
          expect(problems, isEmpty, reason: 'layout overflow');
        });
      }
    }
  }
}
