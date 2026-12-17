import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/settings/settings_cubit.dart';
import 'package:to_do_task/core/theme/app_theme.dart';
import 'package:to_do_task/home/pages/home_page.dart';

void main() {
  testWidgets('Add with an empty field opens the new-task sheet', (t) async {
    SharedPreferences.setMockInitialValues({});
    await SharedPrefHelper.init();
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate
      ],
      home: BlocProvider(
        create: (_) => SettingsCubit(),
        child: const HomePage(),
      ),
    ));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Add'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    // Empty field: "Add" opens the full new-task sheet.
    expect(find.text('New task'), findsOneWidget);
  });
}
