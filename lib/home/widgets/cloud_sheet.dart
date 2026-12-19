import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/core/cloud/cloud_sync.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';

/// Settings → Tools → Cloud save: "Only on this phone" or "Phone + cloud"
/// (Google sign-in), with the save status and restore / turn off.
Future<void> showCloudSheet(BuildContext context) {
  AppFirebase.instance.screen('cloud_save');
  FocusManager.instance.primaryFocus?.unfocus();
  return showAppSheet<void>(context, builder: (_) => const _CloudSheet());
}

const _green = Color(0xFF30D158);
const _blue = Color(0xFF0A84FF);

class _CloudSheet extends StatefulWidget {
  const _CloudSheet();

  @override
  State<_CloudSheet> createState() => _CloudSheetState();
}

class _CloudSheetState extends State<_CloudSheet>
    with SingleTickerProviderStateMixin {
  final _cloud = CloudSync.instance;
  late final _float = AnimationController(
      vsync: this, duration: const Duration(seconds: 3))
    ..repeat();
  bool _busy = false;
  String? _msg;
  bool _ok = true;

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  void _say(String m, {bool ok = true}) => setState(() {
        _msg = m;
        _ok = ok;
      });

  Future<void> _work(Future<void> Function() job) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      await job();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _turnOn() => _work(() async {
        HapticFeedback.selectionClick();
        final tr = context.tr;
        final r = await _cloud.signIn();
        if (!mounted) return;
        switch (r.error) {
          case null:
            HapticFeedback.heavyImpact();
            _say(r.restored > 0 ? tr.cloudRestored(r.restored) : tr.cloudOnDone);
          case CloudSignInError.canceled:
            break;
          case CloudSignInError.notSetUp:
            _say(tr.cloudNotSetUp, ok: false);
          case CloudSignInError.failed:
            _say(tr.cloudFailed, ok: false);
        }
      });

  Future<void> _turnOff({bool delete = false}) => _work(() async {
        final tr = context.tr;
        if (delete) {
          final yes = await showCupertinoDialog<bool>(
            context: context,
            builder: (c) => CupertinoAlertDialog(
              content: Text(tr.cloudDeleteAsk),
              actions: [
                CupertinoDialogAction(
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(tr.cancel2),
                ),
                CupertinoDialogAction(
                  isDestructiveAction: true,
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(tr.cloudDeleteYes),
                ),
              ],
            ),
          );
          if (yes != true) return;
        }
        HapticFeedback.mediumImpact();
        await _cloud.turnOff(deleteCopy: delete);
        if (mounted) _say(tr.cloudOffDone);
      });

  Future<void> _restore() => _work(() async {
        final tr = context.tr;
        try {
          final n = await _cloud.restore();
          if (mounted) _say(tr.cloudRestored(n));
        } catch (_) {
          if (mounted) _say(tr.cloudWaiting, ok: false);
        }
      });

  String _statusText(AppStrings tr) {
    switch (_cloud.status) {
      case CloudStatus.saving:
        return tr.cloudSaving;
      case CloudStatus.waiting:
        return tr.cloudWaiting;
      case CloudStatus.off:
      case CloudStatus.saved:
        final at = _cloud.lastSaved;
        if (at == null) return tr.cloudSaved;
        final min = DateTime.now().difference(at).inMinutes;
        return tr.cloudSavedAgo(min < 1 ? tr.cloudJustNow : tr.cloudMinAgo(min));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    return ListenableBuilder(
      listenable: _cloud,
      builder: (context, _) {
        final on = _cloud.isOn;
        final user = _cloud.user;
        return SheetSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SheetHeader(
                title: tr.cloudTitle,
                icon: CupertinoIcons.cloud,
                subtitle: tr.cloudSubtitle,
              ),
              const SizedBox(height: 14),
              // The cloud floats gently; little dots go up while saving.
              Center(
                child: SizedBox(
                  height: 110,
                  width: 160,
                  child: AnimatedBuilder(
                    animation: _float,
                    builder: (_, child) {
                      final t = _float.value * 2 * math.pi;
                      final saving =
                          _busy || _cloud.status == CloudStatus.saving;
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          if (on || saving)
                            for (var i = 0; i < 3; i++)
                              Positioned(
                                bottom: 6 +
                                    ((_float.value + i / 3) % 1) * 60,
                                left: 58.0 + i * 20,
                                child: Opacity(
                                  opacity: (1 - (_float.value + i / 3) % 1) *
                                      (saving ? 0.9 : 0.35),
                                  child: Icon(CupertinoIcons.arrow_up,
                                      size: 14, color: on ? _green : _blue),
                                ),
                              ),
                          Transform.translate(
                            offset: Offset(0, math.sin(t) * 6),
                            child: Transform.scale(
                              scale: 1 + math.sin(t) * 0.02,
                              child: child,
                            ),
                          ),
                          if (on)
                            Positioned(
                              right: 28,
                              bottom: 14,
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: 1),
                                duration: const Duration(milliseconds: 600),
                                curve: Curves.elasticOut,
                                builder: (_, v, c) =>
                                    Transform.scale(scale: v, child: c),
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    color: p.surface,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                      CupertinoIcons.checkmark_circle_fill,
                                      color: _green,
                                      size: 26),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                    child: Image.asset('assets/emoji/t_cloud.png', height: 92),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _Choice(
                selected: !on,
                color: _blue,
                icon: CupertinoIcons.device_phone_portrait,
                title: tr.cloudPhone,
                subtitle: tr.cloudPhoneSub,
                onTap: on && !_busy ? () => _turnOff() : null,
              ),
              const SizedBox(height: 10),
              _Choice(
                selected: on,
                color: _green,
                icon: CupertinoIcons.cloud_fill,
                title: tr.cloudBoth,
                subtitle: on && user?.email != null
                    ? user!.email!
                    : tr.cloudBothSub,
                busy: _busy && !on,
                onTap: !on && !_busy ? _turnOn : null,
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                child: _msg == null
                    ? const SizedBox(width: double.infinity)
                    : Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: (_ok ? _green : p.danger)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                                _ok
                                    ? CupertinoIcons.checkmark_circle_fill
                                    : CupertinoIcons.exclamationmark_circle_fill,
                                color: _ok ? _green : p.danger,
                                size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(_msg!,
                                  style: TextStyle(
                                      color: p.textPrimary,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ),
              ),
              if (on) ...[
                const SizedBox(height: 14),
                _Row(
                  icon: _cloud.status == CloudStatus.waiting
                      ? CupertinoIcons.wifi_exclamationmark
                      : CupertinoIcons.cloud_upload_fill,
                  color: _cloud.status == CloudStatus.waiting
                      ? const Color(0xFFFF9F0A)
                      : _green,
                  title: _statusText(tr),
                  trailing: _cloud.status == CloudStatus.saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(tr.cloudSaveNow,
                          style: const TextStyle(
                              color: _blue,
                              fontWeight: FontWeight.w700,
                              fontSize: 13)),
                  onTap: () => _cloud.saveNow(force: true),
                ),
                _Row(
                  icon: CupertinoIcons.cloud_download_fill,
                  color: _blue,
                  title: tr.cloudRestore,
                  onTap: _busy ? null : _restore,
                ),
                _Row(
                  icon: CupertinoIcons.trash_fill,
                  color: p.danger,
                  title: tr.cloudDelete,
                  danger: true,
                  onTap: _busy ? null : () => _turnOff(delete: true),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(CupertinoIcons.photo_on_rectangle,
                      size: 16, color: p.textHint),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(tr.cloudMediaNote,
                        style: TextStyle(
                            color: p.textHint, fontSize: 12, height: 1.4)),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.selected,
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.busy = false,
  });

  final bool selected;
  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: selected ? color.withValues(alpha: 0.13) : p.chip,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: selected ? color : Colors.transparent, width: 1.6),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15.5)),
                      const SizedBox(height: 2),
                      Text(subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 12.5,
                              height: 1.3)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (c, a) =>
                      ScaleTransition(scale: a, child: c),
                  child: busy
                      ? const SizedBox(
                          key: ValueKey('busy'),
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.2))
                      : Icon(
                          selected
                              ? CupertinoIcons.checkmark_circle_fill
                              : CupertinoIcons.circle,
                          key: ValueKey(selected),
                          color: selected ? color : p.textHint,
                          size: 26),
                ),
              ],
            ),
          ),
        ),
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
                          fontSize: 14.5)),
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
