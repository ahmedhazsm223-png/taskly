import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:to_do_task/core/home_widget/app_home_widget.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/launcher/app_launcher.dart';
import 'package:to_do_task/core/security/lock_screen.dart';
import 'package:to_do_task/core/notifications/app_local_notifications.dart';
import 'package:to_do_task/core/settings/settings_cubit.dart';
import 'package:to_do_task/core/theme/app_theme.dart';
import 'package:to_do_task/home/background/task_background.dart';
import 'package:to_do_task/welcome/app_start.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SharedPrefHelper.init();
  // Crash reports + the feedback box (the app works without it too).
  await AppFirebase.instance.init();
  await AppLocalNotifications.instance
      .init(onBackgroundTap: notificationBackground);
  await initializeDateFormatting();
  // "0122…" numbers on WhatsApp get the country code of the SIM card.
  await AppLauncher.instance.loadCountryCode();
  // Check boxes on the home screen widget work even when the app is closed.
  await AppHomeWidget.instance.onBackgroundClick(homeWidgetBackground);
  runApp(const MyApp());
}

final _navigatorKey = GlobalKey<NavigatorState>();

/// Sends each named page the user opens to Analytics.
class _ScreenLog extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final name = route.settings.name;
    if (name != null && name != '/') AppFirebase.instance.screen(name);
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SettingsCubit(),
      child: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, settings) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Taskly',
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          // system = follow the phone; light/dark = user's choice.
          themeMode: settings.themeMode,
          locale: settings.locale,
          supportedLocales: AppStrings.supportedLocales,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          navigatorKey: _navigatorKey,
          navigatorObservers: [_ScreenLog()],
          // Text size: the phone's size × the one chosen in Taskly, within
          // limits the layout can take. Then the App lock on top.
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            final phone = mq.textScaler.scale(100) / 100;
            final scale = (phone * settings.textScale).clamp(0.85, 1.45);
            return MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(scale)),
              child: AppLockGate(
                navigatorKey: _navigatorKey,
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          // Splash → name (first time) → home.
          home: const AppStart(),
        ),
      ),
    );
  }
}
