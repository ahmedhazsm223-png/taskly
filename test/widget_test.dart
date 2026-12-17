import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/main.dart';
import 'package:to_do_task/welcome/name_page.dart';

/// Start flow: splash → name (first time only) → home with a greeting.
void main() {
  setUpAll(() => initializeDateFormatting());

  Future<void> start(WidgetTester t, Map<String, Object> saved) async {
    SharedPreferences.setMockInitialValues(saved);
    await SharedPrefHelper.init();
    await t.pumpWidget(const MyApp());
    await t.pump(const Duration(milliseconds: 2200)); // splash
    await t.pump(const Duration(milliseconds: 600)); // fade
    await t.pump(const Duration(seconds: 2)); // greeting / bar animations
  }

  testWidgets('first launch asks for the name, then greets', (t) async {
    await start(t, {'language': 'en'});
    expect(find.byType(NamePage), findsOneWidget);

    await t.enterText(find.byType(TextField), 'Sara');
    await t.pump();
    await t.tap(find.text("Let's go"));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(seconds: 2));

    expect(find.byType(NamePage), findsNothing);
    expect(find.textContaining('Sara'), findsOneWidget);
    expect(SharedPrefHelper.instance.getString('user_name'), 'Sara');
  });

  testWidgets('name is not asked again', (t) async {
    await start(t, {'language': 'en', 'user_name': 'Omar'});
    expect(find.byType(NamePage), findsNothing);
    expect(find.textContaining('Omar'), findsOneWidget);
  });
}
