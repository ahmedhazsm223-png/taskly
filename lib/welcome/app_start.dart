import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:to_do_task/core/settings/settings_cubit.dart';
import 'package:to_do_task/home/pages/home_page.dart';

import 'name_page.dart';
import 'splash_page.dart';

/// What the app shows on launch: splash → (first time: name) → home.
class AppStart extends StatefulWidget {
  const AppStart({super.key});

  @override
  State<AppStart> createState() => _AppStartState();
}

enum _Step { splash, name, home }

class _AppStartState extends State<AppStart> {
  _Step _step = _Step.splash;

  void _afterSplash() {
    final hasName = context.read<SettingsCubit>().state.hasName;
    setState(() => _step = hasName ? _Step.home : _Step.name);
  }

  void _saveName(String name) {
    context.read<SettingsCubit>().setUserName(name);
    setState(() => _step = _Step.home);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
          scale: Tween(begin: 0.97, end: 1.0).animate(a),
          child: child,
        ),
      ),
      child: switch (_step) {
        _Step.splash =>
          SplashPage(key: const ValueKey('splash'), onDone: _afterSplash),
        _Step.name => NamePage(key: const ValueKey('name'), onSaved: _saveName),
        _Step.home => const HomePage(key: ValueKey('home')),
      },
    );
  }
}
