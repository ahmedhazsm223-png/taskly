import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/security/app_lock.dart';
import 'package:to_do_task/core/security/lock_screen.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';

/// Settings → Tools → App lock: turn on (new PIN twice), fingerprint,
/// change PIN, turn off (asks the PIN first).
Future<void> showAppLockSheet(BuildContext context) {
  AppFirebase.instance.screen('app_lock');
  FocusManager.instance.primaryFocus?.unfocus();
  return showAppSheet<void>(context, builder: (_) => const _AppLockSheet());
}

enum _Step { home, newPin, confirm, verifyOff, verifyChange }

class _AppLockSheet extends StatefulWidget {
  const _AppLockSheet();

  @override
  State<_AppLockSheet> createState() => _AppLockSheetState();
}

class _AppLockSheetState extends State<_AppLockSheet> {
  final _lock = AppLock.instance;
  _Step _step = _Step.home;
  String _first = '';
  bool _canBio = false;
  String? _done; // little green message

  @override
  void initState() {
    super.initState();
    _lock.canUseBiometric().then((v) {
      if (mounted) setState(() => _canBio = v);
    });
  }

  void _go(_Step s) {
    HapticFeedback.selectionClick();
    setState(() {
      _step = s;
      _done = null;
    });
  }

  Future<bool> _onPin(String pin) async {
    final tr = context.tr;
    switch (_step) {
      case _Step.newPin:
        _first = pin;
        setState(() => _step = _Step.confirm);
        return true;
      case _Step.confirm:
        if (pin != _first) return false;
        final wasOn = _lock.enabled;
        await _lock.setPin(pin);
        if (!wasOn && _canBio) await _lock.setBiometric(true);
        setState(() {
          _step = _Step.home;
          _done = wasOn ? tr.lockPinChanged : tr.lockOnDone;
        });
        return true;
      case _Step.verifyOff:
        if (!_lock.check(pin)) return false;
        await _lock.turnOff();
        setState(() {
          _step = _Step.home;
          _done = tr.lockOffDone;
        });
        return true;
      case _Step.verifyChange:
        if (!_lock.check(pin)) return false;
        setState(() => _step = _Step.newPin);
        return true;
      case _Step.home:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;

    final Widget body;
    if (_step == _Step.home) {
      body = Column(
        key: const ValueKey('home'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetHeader(
            title: tr.lockSheetTitle,
            icon: CupertinoIcons.lock,
            subtitle: tr.lockSheetSubtitle,
          ),
          const SizedBox(height: 18),
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.7, end: 1),
              duration: const Duration(milliseconds: 650),
              curve: Curves.elasticOut,
              builder: (_, v, c) => Transform.scale(scale: v, child: c),
              child: Image.asset('assets/emoji/t_lock.png', height: 96),
            ),
          ),
          const SizedBox(height: 14),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            child: _done == null
                ? const SizedBox(width: double.infinity)
                : Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF30D158).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(CupertinoIcons.checkmark_circle_fill,
                            color: Color(0xFF30D158), size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(_done!,
                              style: TextStyle(
                                  color: p.textPrimary,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
          ),
          if (!_lock.enabled) ...[
            Text(tr.lockExplain,
                style: TextStyle(color: p.textSecondary, height: 1.45)),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _go(_Step.newPin),
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: p.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(CupertinoIcons.lock_fill, size: 18),
                label: Text(tr.lockTurnOn,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
          ] else ...[
            if (_canBio)
              _Row(
                icon: Icons.fingerprint_rounded,
                color: const Color(0xFF5E5CE6),
                title: tr.lockUseFingerprint,
                trailing: CupertinoSwitch(
                  value: _lock.useBiometric,
                  activeTrackColor: p.primary,
                  onChanged: (v) async {
                    HapticFeedback.selectionClick();
                    await _lock.setBiometric(v);
                    setState(() {});
                  },
                ),
              ),
            _Row(
              icon: CupertinoIcons.number,
              color: const Color(0xFF0A84FF),
              title: tr.lockChangePin,
              onTap: () => _go(_Step.verifyChange),
            ),
            _Row(
              icon: CupertinoIcons.lock_open_fill,
              color: p.danger,
              title: tr.lockTurnOff,
              danger: true,
              onTap: () => _go(_Step.verifyOff),
            ),
            const SizedBox(height: 6),
            Text(tr.lockNote,
                style: TextStyle(color: p.textHint, fontSize: 12)),
          ],
        ],
      );
    } else {
      final (title, sub) = switch (_step) {
        _Step.newPin => (tr.lockNewPin, tr.lockNewPinHint),
        _Step.confirm => (tr.lockConfirmPin, tr.lockConfirmHint),
        _ => (tr.lockTitle, tr.lockEnterPin),
      };
      body = Column(
        key: const ValueKey('pad'),
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => _go(_Step.home),
              icon: Icon(CupertinoIcons.back, color: p.textPrimary),
            ),
          ),
          PinPad(
            compact: true,
            buddy: true,
            title: title,
            subtitle: sub,
            onDone: _onPin,
          ),
          const SizedBox(height: 8),
        ],
      );
    }

    return SheetSurface(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (c, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(0.06, 0), end: Offset.zero)
                .animate(a),
            child: c,
          ),
        ),
        child: body,
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.color,
    required this.title,
    this.trailing,
    this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.chip,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(title,
                      style: TextStyle(
                          color: danger ? p.danger : p.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 15)),
                ),
                trailing ??
                    Icon(CupertinoIcons.chevron_forward,
                        size: 16, color: p.textHint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
