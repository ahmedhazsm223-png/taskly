import 'dart:async';
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/security/app_lock.dart';
import 'package:to_do_task/core/security/lock_buddy.dart';
import 'package:to_do_task/core/theme/app_colors.dart';

/// Covers the app with the lock screen when App lock is on: at start, and
/// when you come back after [AppLock.relockAfter]. Put it in
/// MaterialApp.builder; give it the app's navigator key so the back button
/// can't close pages behind the lock.
class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.navigatorKey, required this.child});

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  final _lock = AppLock.instance;
  late bool _locked = _lock.enabled;
  DateTime? _leftAt;
  Route<void>? _blocker;

  /// The app is in the background (or the app switcher is open): blur it,
  /// so nobody sees the tasks in the recent apps list.
  bool _away = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lock.addListener(_onLockChange);
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _block());
  }

  /// An alarm opened or closed (it can happen while building pages, so
  /// wait for the end of the frame).
  void _onLockChange() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {});
      // The alarm is gone: lock Taskly again behind it.
      if (!_lock.alarmOnTop && _locked) {
        final r = _blocker;
        if (r != null && !r.isActive) _blocker = null;
        _block();
      }
    });
  }

  @override
  void dispose() {
    _lock.removeListener(_onLockChange);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final away = state != AppLifecycleState.resumed;
    if (away != _away) setState(() => _away = away);
    if (state == AppLifecycleState.paused) {
      _leftAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      if (!_locked &&
          _lock.enabled &&
          left != null &&
          DateTime.now().difference(left) >= AppLock.relockAfter) {
        setState(() => _locked = true);
        _block();
      }
    }
  }

  /// An empty page on top that says no to "back" while locked.
  void _block() {
    final nav = widget.navigatorKey.currentState;
    if (nav == null || _blocker != null || !_locked || _lock.alarmOnTop) return;
    final r = PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, __, ___) => const PopScope(
        canPop: false,
        child: SizedBox.shrink(),
      ),
    );
    _blocker = r;
    nav.push(r);
  }

  void _unlock() {
    final r = _blocker;
    _blocker = null;
    if (r != null && r.isActive) {
      widget.navigatorKey.currentState?.removeRoute(r);
    }
    setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 520),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            // Unlocked: the lock screen slides up and fades away.
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, -0.18),
                  end: Offset.zero,
                ).animate(a),
                child: child,
              ),
            ),
            child: _locked && !_lock.alarmOnTop
                ? LockScreen(key: const ValueKey('lock'), onUnlock: _unlock)
                : const SizedBox.shrink(key: ValueKey('open')),
          ),
        ),
        // Privacy blur in the background (the lock screen hides it anyway).
        if (_away && !_locked) const Positioned.fill(child: _PrivacyBlur()),
      ],
    );
  }
}

/// "Taskly is locked": the PIN pad, and the fingerprint button.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.onUnlock});

  final VoidCallback onUnlock;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _lock = AppLock.instance;
  bool _bio = false;
  bool _camera = false; // panda holds the camera during face / fingerprint
  bool _celebrate = false;

  @override
  void initState() {
    super.initState();
    _initBio();
  }

  Future<void> _initBio() async {
    if (!_lock.useBiometric || !await _lock.canUseBiometric()) return;
    if (!mounted) return;
    setState(() => _bio = true);
    // Wait for the screen to show, then ask right away.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (mounted && _lock.mayAutoPrompt) _askBio();
  }

  Future<void> _askBio() async {
    setState(() {
      _camera = true;
      _celebrate = false;
    });
    final ok = await _lock.askBiometric(context.tr.lockReason);
    if (!mounted) return;
    if (ok) {
      HapticFeedback.mediumImpact();
      // Click! Flash, a smile, then open.
      setState(() => _celebrate = true);
      Future<void>.delayed(const Duration(milliseconds: 900), widget.onUnlock);
    } else {
      setState(() => _camera = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    return Material(
      color: p.background,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: PinPad(
              title: tr.lockTitle,
              subtitle: tr.lockEnterPin,
              buddy: true,
              camera: _camera,
              celebrate: _celebrate,
              onBiometric: _bio ? _askBio : null,
              onDone: (pin) async {
                final ok = _lock.check(pin);
                // Let the bear be happy for a moment, then open.
                if (ok) {
                  Future<void>.delayed(
                      const Duration(milliseconds: 850), widget.onUnlock);
                }
                return ok;
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Four dots and a number pad. [onDone] gets the PIN; return false and the
/// dots shake and clear. Used by the lock screen and the App lock sheet.
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onDone,
    this.header,
    this.onBiometric,
    this.compact = false,
    this.buddy = false,
    this.camera = false,
    this.celebrate = false,
  });

  /// The panda holds up a camera (face / fingerprint unlock).
  final bool camera;

  /// Set to true to make the panda happy (unlocked another way).
  final bool celebrate;

  /// Show the animated bear above the dots (and the 👁 button).
  final bool buddy;

  final String title;
  final String subtitle;
  final Future<bool> Function(String pin) onDone;
  final Widget? header;
  final VoidCallback? onBiometric;

  /// Smaller keys, for a bottom sheet.
  final bool compact;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  String _pin = '';
  bool _wrong = false;
  bool _busy = false;
  Timer? _tick;
  BuddyMood _mood = BuddyMood.idle;

  /// Where the panda looks: the last typed dot, -1 (left) … 1 (right).
  /// Arabic puts the first dot on the right, so it is flipped there.
  double? get _look {
    if (_pin.isEmpty) return null;
    const half = (AppLock.pinLength - 1) / 2;
    final v = (_pin.length - 1 - half) / half;
    return Directionality.of(context) == TextDirection.rtl ? -v : v;
  }
  bool _show = false; // 👁: show the numbers

  void _setMood(BuddyMood m, Duration back) {
    setState(() => _mood = m);
    Future<void>.delayed(back, () {
      if (mounted && _mood == m) setState(() => _mood = BuddyMood.idle);
    });
  }

  @override
  void initState() {
    super.initState();
    _startTick();
  }

  @override
  void didUpdateWidget(PinPad old) {
    super.didUpdateWidget(old);
    if (widget.celebrate && !old.celebrate) {
      _setMood(BuddyMood.happy, const Duration(milliseconds: 1400));
    }
    // A new step (e.g. "Enter it again"): start empty.
    if (old.subtitle != widget.subtitle) {
      _pin = '';
      _wrong = false;
    }
  }

  void _startTick() {
    _tick?.cancel();
    if (AppLock.instance.waitSeconds == 0) return;
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {});
      if (AppLock.instance.waitSeconds == 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _shake.dispose();
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _tap(String d) async {
    if (_busy || _pin.length >= AppLock.pinLength) return;
    if (AppLock.instance.waitSeconds > 0) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin += d;
      _wrong = false;
    });
    if (_pin.length < AppLock.pinLength) return;
    _busy = true;
    // Let the last dot fill before checking.
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final ok = await widget.onDone(_pin);
    _busy = false;
    if (!mounted) return;
    if (ok) {
      HapticFeedback.mediumImpact();
      setState(() => _pin = '');
      if (widget.buddy) {
        _setMood(BuddyMood.happy, const Duration(milliseconds: 1100));
      }
      return;
    }
    HapticFeedback.heavyImpact();
    setState(() => _wrong = true);
    if (widget.buddy) {
      _setMood(BuddyMood.sad, const Duration(milliseconds: 2300));
    }
    await _shake.forward(from: 0);
    if (!mounted) return;
    setState(() => _pin = '');
    _startTick();
  }

  void _back() {
    if (_pin.isEmpty || _busy) return;
    HapticFeedback.selectionClick();
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final wait = AppLock.instance.waitSeconds;
    final key = widget.compact ? 64.0 : 74.0;
    final gap = widget.compact ? 14.0 : 22.0;

    Widget digit(String d) => _Key(
          size: key,
          onTap: () => _tap(d),
          semantics: d,
          child: Text(
            d,
            style: TextStyle(
              color: p.textPrimary,
              fontSize: widget.compact ? 26 : 30,
              fontWeight: FontWeight.w500,
            ),
          ),
        );

    Widget row(List<Widget> keys) => Padding(
          padding: EdgeInsets.only(bottom: gap * 0.7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < keys.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                keys[i],
              ],
            ],
          ),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.buddy) ...[
          LockBuddy(
            size: widget.compact ? 100 : 140,
            // Binoculars go down to show the happy eyes.
            peeking: _show && _mood == BuddyMood.idle && !widget.camera,
            camera: widget.camera,
            // Hidden PIN being typed: one paw covers the eye on the side
            // of the dot being typed (left dots → left eye, then right).
            coverSide: _show || _pin.isEmpty || _mood != BuddyMood.idle
                ? 0
                : (_look ?? 0) < 0
                    ? -1
                    : 1,
            mood: _mood,
            look: _look,
          ),
          SizedBox(height: widget.compact ? 10 : 18),
        ] else if (widget.header != null) ...[
          widget.header!,
          const SizedBox(height: 22),
        ],
        Text(
          widget.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: p.textPrimary,
            fontSize: widget.compact ? 20 : 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(
            wait > 0
                ? tr.lockWait(wait)
                : _wrong
                    ? tr.lockWrong
                    : widget.subtitle,
            key: ValueKey('$wait$_wrong${widget.subtitle}'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _wrong || wait > 0 ? p.danger : p.textSecondary,
              fontSize: 14,
            ),
          ),
        ),
        SizedBox(height: widget.compact ? 20 : 30),
        // The dots (shake when wrong).
        AnimatedBuilder(
          animation: _shake,
          builder: (_, child) => Transform.translate(
            offset: Offset(sin(_shake.value * pi * 6) * 14 * (1 - _shake.value), 0),
            child: child,
          ),
          child: Semantics(
            label: tr.lockDigits(_pin.length, AppLock.pinLength),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Same width as the eye button, so the dots stay centered.
                if (widget.buddy) const SizedBox(width: 40),
                for (var i = 0; i < AppLock.pinLength; i++)
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    transitionBuilder: (c, a) =>
                        ScaleTransition(scale: a, child: c),
                    child: _show && i < _pin.length
                        // 👁 on: the number itself.
                        ? SizedBox(
                            key: ValueKey('n$i${_pin[i]}'),
                            width: 36,
                            child: Text(
                              _pin[i],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _wrong ? p.danger : p.textPrimary,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        : AnimatedContainer(
                            key: ValueKey('d$i'),
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutBack,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            width: i < _pin.length ? 16 : 14,
                            height: i < _pin.length ? 16 : 14,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i >= _pin.length
                                  ? Colors.transparent
                                  : _wrong
                                      ? p.danger
                                      : p.primary,
                              border: Border.all(
                                color: _wrong ? p.danger : p.textHint,
                                width: 1.6,
                              ),
                            ),
                          ),
                  ),
                if (widget.buddy)
                  SizedBox(
                    width: 40,
                    child: IconButton(
                      tooltip: _show ? tr.lockHidePin : tr.lockShowPin,
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(() => _show = !_show);
                      },
                      icon: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          _show ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
                          key: ValueKey(_show),
                          size: 20,
                          color: _show ? p.primary : p.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(height: widget.compact ? 24 : 40),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 250),
          opacity: wait > 0 ? 0.35 : 1,
          child: Column(
            children: [
              row([digit('1'), digit('2'), digit('3')]),
              row([digit('4'), digit('5'), digit('6')]),
              row([digit('7'), digit('8'), digit('9')]),
              row([
                widget.onBiometric == null
                    ? SizedBox(width: key, height: key)
                    : _Key(
                        size: key,
                        plain: true,
                        onTap: widget.onBiometric!,
                        semantics: tr.lockUseFingerprint,
                        child: Icon(Icons.fingerprint_rounded,
                            size: 34, color: p.primary),
                      ),
                digit('0'),
                _Key(
                  size: key,
                  plain: true,
                  onTap: _back,
                  semantics: tr.lockDelete,
                  child: Icon(CupertinoIcons.delete_left,
                      size: 26, color: p.textSecondary),
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }
}

/// A round key that sinks a little when pressed.
class _Key extends StatefulWidget {
  const _Key({
    required this.size,
    required this.onTap,
    required this.child,
    required this.semantics,
    this.plain = false,
  });

  final double size;
  final VoidCallback onTap;
  final Widget child;
  final String semantics;
  final bool plain;

  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: widget.semantics,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) {
          setState(() => _down = false);
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _down ? 0.9 : 1,
          duration: const Duration(milliseconds: 120),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: widget.size,
            height: widget.size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.plain
                  ? Colors.transparent
                  : _down
                      ? p.highlight
                      : p.chip,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// A strong blur with the app's mark in the middle.
class _PrivacyBlur extends StatelessWidget {
  const _PrivacyBlur();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: ColoredBox(
            color: Colors.black.withValues(alpha: 0.35),
            child: Center(
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25), width: 1.2),
                ),
                child: const Icon(CupertinoIcons.lock_fill,
                    size: 38, color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
