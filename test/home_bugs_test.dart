import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/settings/settings_cubit.dart';
import 'package:to_do_task/core/theme/app_theme.dart';
import 'package:to_do_task/home/pages/home_page.dart';

Future<void> pumpApp(WidgetTester t, {Size size = const Size(411, 914)}) async {
  SharedPreferences.setMockInitialValues({});
  await SharedPrefHelper.init();
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(BlocProvider(
    create: (_) => SettingsCubit(),
    child: MaterialApp(
      theme: AppTheme.light,
      locale: const Locale('en'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const HomePage(),
    ),
  ));
  await t.pump(const Duration(seconds: 1));
}

void main() {
  for (final size in const [Size(320, 568), Size(411, 914), Size(430, 932)]) {
    testWidgets('header buttons stay at the end with no tasks ($size)',
        (t) async {
      await pumpApp(t, size: size);
      final gear = t.getRect(find.byIcon(CupertinoIcons.gear));
      expect(size.width - gear.right, lessThan(45));
    });

    testWidgets('home header has no streak badge ($size)', (t) async {
      await pumpApp(t, size: size);
      expect(find.textContaining('🔥'), findsNothing);
    });
  }

  testWidgets('keyboard does not come back after a sheet closes', (t) async {
    await pumpApp(t);
    await t.tap(find.byType(TextField).first);
    await t.enterText(find.byType(TextField).first, 'hello');
    await t.pump();
    expect(t.testTextInput.isVisible, isTrue, reason: 'keyboard is open');

    // Open settings, then close it.
    await t.tap(find.byIcon(CupertinoIcons.gear));
    await t.pump(const Duration(seconds: 1));
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pump(const Duration(seconds: 1));

    expect(t.testTextInput.isVisible, isFalse,
        reason: 'keyboard must not come back after the sheet closes');
  });
}
