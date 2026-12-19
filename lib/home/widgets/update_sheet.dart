import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/launcher/app_launcher.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/update/app_update.dart';
import 'package:to_do_task/core/update/code_push.dart';
import 'package:to_do_task/core/update/inbox.dart';
import 'package:to_do_task/core/update/update_badge.dart';
import 'package:to_do_task/core/notifications/app_local_notifications.dart';
import 'package:to_do_task/home/widgets/app_snack_bar.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';

/// After the app opens: Remote Config (messages → bell, "must update"
/// opens by itself) and Shorebird (downloads a patch, then offers Restart).
Future<void> checkForUpdateOnStart(BuildContext context) async {
  final up = AppUpdate.instance;
  final ok = await up.check(now: true);
  if (!context.mounted) return;
  if (ok && up.shouldAsk) {
    await showUpdateSheet(context);
    return;
  }
  await checkForPatch(context, snack: true);
}

/// Id of the "Update downloaded ✨" phone notification.
const updateNotificationId = 777002;

/// Payload of that notification: tapping it opens "App updates".
const updatePayload = 'updates';

/// Downloads a new Shorebird patch. When one is ready: a phone
/// notification (once per patch) and, with [snack], a bar with Restart.
Future<void> checkForPatch(BuildContext context, {bool snack = false}) async {
  final cp = CodePush.instance;
  final ready = await cp.check();
  if (!ready || !context.mounted) return;
  final tr = context.tr;
  final next = cp.next ?? 0;
  final prefs = SharedPrefHelper.instance;
  if (next > (prefs.getInt('upd_notified_patch') ?? 0)) {
    await prefs.setInt('upd_notified_patch', next);
    final notes = AppUpdate.instance.patchNotes(tr.isAr);
    AppLocalNotifications.instance.showNow(
      id: updateNotificationId,
      title: tr.updPatchReady,
      body: notes.isNotEmpty ? notes : tr.updPatchSub,
      payload: updatePayload,
    );
  }
  if (snack && context.mounted) {
    showAppSnackBar(context, tr.updPatchReady,
        actionLabel: tr.updRestart, onAction: cp.restart);
  }
}

/// The bell on the home screen: your messages. With unread messages it
/// turns into a glowing purple-blue button that rings now and then, with
/// a red badge showing how many.
class NewsBell extends StatefulWidget {
  const NewsBell({super.key, this.size = 44});

  final double size;

  @override
  State<NewsBell> createState() => _NewsBellState();
}

class _NewsBellState extends State<NewsBell>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200))
    ..repeat();

  static const _from = Color(0xFF7B61FF);
  static const _to = Color(0xFF4FACFE);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  /// A swing that slows down, like a real bell (first 40% of each round).
  double _swing(double t) {
    if (t > 0.4) return 0;
    final k = t / 0.4;
    return math.sin(k * 5 * math.pi) * 0.32 * (1 - k);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final size = widget.size;
    return ListenableBuilder(
      listenable: Inbox.instance,
      builder: (context, _) {
        final unread = Inbox.instance.unread;
        final dot = unread > 0;
        return Semantics(
          button: true,
          label: tr.inboxTitle,
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              showInboxSheet(context);
            },
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (context, _) {
                final t = _pulse.value;
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    // Soft glow that breathes while there is news.
                    if (dot)
                      Container(
                        width: size + 10 * math.sin(t * math.pi),
                        height: size + 10 * math.sin(t * math.pi),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _from.withValues(
                              alpha: 0.22 * (1 - math.sin(t * math.pi) * 0.5)),
                        ),
                      ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOutCubic,
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: dot ? null : p.surface,
                        gradient: dot
                            ? const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [_from, _to],
                              )
                            : null,
                        boxShadow: dot
                            ? [
                                BoxShadow(
                                  color: _from.withValues(alpha: 0.45),
                                  blurRadius: 14,
                                  offset: const Offset(0, 5),
                                ),
                              ]
                            : p.shadow,
                      ),
                      child: Transform.rotate(
                        angle: dot ? _swing(t) : 0,
                        alignment: const Alignment(0, -0.6),
                        child: Icon(
                          dot ? CupertinoIcons.bell_fill : CupertinoIcons.bell,
                          color: dot ? Colors.white : p.textPrimary,
                          size: size * 0.46,
                        ),
                      ),
                    ),
                    // Red badge with the number of unread messages.
                    PositionedDirectional(
                      top: -4,
                      end: -4,
                      child: AnimatedScale(
                        scale: dot ? 1 : 0,
                        duration: const Duration(milliseconds: 500),
                        curve: Curves.elasticOut,
                        child: Container(
                          constraints: const BoxConstraints(
                              minWidth: 19, minHeight: 19),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFFFF6B6B), Color(0xFFFF2D55)],
                            ),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: p.background, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFF2D55)
                                    .withValues(alpha: 0.5),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                          child: Text(
                            unread > 9 ? '9+' : '$unread',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                height: 1.1,
                                fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Small red dot for a new update (on the gear and on "App updates").
/// It pops in and pulses softly; gone once "App updates" was opened.
class UpdateDot extends StatelessWidget {
  const UpdateDot({super.key, this.size = 12});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: UpdateBadge.instance,
        builder: (context, _) => AnimatedScale(
          scale: UpdateBadge.instance.show ? 1 : 0,
          duration: const Duration(milliseconds: 500),
          curve: Curves.elasticOut,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: const Color(0xFFFF3B30),
              shape: BoxShape.circle,
              border: Border.all(color: p.surface, width: 2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF3B30).withValues(alpha: 0.55),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Your messages: unread ones have a blue dot. Closing the sheet marks
/// them read; read messages are removed one day later.
Future<void> showInboxSheet(BuildContext context) async {
  AppFirebase.instance.screen('messages');
  FocusManager.instance.primaryFocus?.unfocus();
  // Remove the phone notification (and the dot on the app icon).
  AppLocalNotifications.instance.cancel(Inbox.notificationId);
  // A new message appears in the open sheet as soon as it arrives.
  AppUpdate.instance.check(now: true);
  await showAppSheet<void>(context, builder: (_) => const _InboxSheet());
  await Inbox.instance.markRead();
  // Look for newer messages in the background for next time.
  AppUpdate.instance.check();
}

class _InboxSheet extends StatelessWidget {
  const _InboxSheet();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    return ListenableBuilder(
      listenable: Inbox.instance,
      builder: (context, _) {
        final items = Inbox.instance.items;
        final unread = Inbox.instance.unread;
        return SheetSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SheetHeader(
                title: tr.inboxTitle,
                icon: CupertinoIcons.bell,
                subtitle: unread > 0 ? tr.inboxUnread(unread) : tr.inboxSub,
              ),
              const SizedBox(height: 16),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(CupertinoIcons.bell_slash,
                            size: 46, color: p.textHint),
                        const SizedBox(height: 12),
                        Text(tr.inboxEmpty,
                            style: TextStyle(
                                color: p.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 17)),
                        const SizedBox(height: 4),
                        Text(tr.inboxEmptySub,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.textSecondary)),
                      ],
                    ),
                  ),
                )
              else ...[
                for (final (i, m) in items.indexed)
                  TweenAnimationBuilder<double>(
                    key: ValueKey(m.id),
                    tween: Tween(begin: 0, end: 1),
                    duration: Duration(milliseconds: 380 + i * 90),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, child) => Opacity(
                      opacity: v,
                      child: Transform.translate(
                          offset: Offset(0, 24 * (1 - v)), child: child),
                    ),
                    child: Dismissible(
                      key: ValueKey('d${m.id}'),
                      onDismissed: (_) => Inbox.instance.remove(m.id),
                      child: _MessageCard(message: m),
                    ),
                  ),
                Row(
                  children: [
                    Icon(CupertinoIcons.clock, size: 14, color: p.textHint),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(tr.inboxAutoDelete,
                          style: TextStyle(color: p.textHint, fontSize: 12)),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 4),
            ],
          ),
        );
      },
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message});

  final InboxMessage message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    const blue = Color(0xFF0A84FF);
    final read = message.isRead;
    final ago = DateTime.now().difference(message.at);
    final when = ago.inMinutes < 1
        ? tr.cloudJustNow
        : ago.inHours < 1
            ? tr.cloudMinAgo(ago.inMinutes)
            : ago.inDays < 1
                ? tr.hoursAgo(ago.inHours)
                : tr.daysAgo(ago.inDays);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: read ? p.chip : blue.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: read ? Colors.transparent : blue.withValues(alpha: 0.4)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: read ? null : () => Inbox.instance.markRead(message.id),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Image.asset('assets/emoji/t_feedback.png',
                  width: 34, height: 34, cacheWidth: 102),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr.updNote,
                            style: TextStyle(
                                color: p.textPrimary,
                                fontWeight:
                                    read ? FontWeight.w600 : FontWeight.w800,
                                fontSize: 14.5),
                          ),
                        ),
                        Text(when,
                            style: TextStyle(
                                color: p.textHint, fontSize: 12)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(message.text(ar),
                        style: TextStyle(
                            color: read ? p.textSecondary : p.textPrimary,
                            fontSize: 15,
                            height: 1.45)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                            read
                                ? CupertinoIcons.checkmark_alt
                                : CupertinoIcons.circle_fill,
                            size: read ? 14 : 9,
                            color: read ? p.textHint : blue),
                        const SizedBox(width: 5),
                        Text(read ? tr.inboxRead : tr.inboxNew,
                            style: TextStyle(
                                color: read ? p.textHint : blue,
                                fontSize: 12,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Settings → Tools → App updates (also opened by itself on start).
Future<void> showUpdateSheet(BuildContext context, {bool checkNow = false}) {
  AppFirebase.instance.screen('app_updates');
  FocusManager.instance.primaryFocus?.unfocus();
  // Looked at: no more red dot (or notification) for this update.
  UpdateBadge.instance.seen();
  AppLocalNotifications.instance.cancel(updateNotificationId);
  final must = AppUpdate.instance.mustUpdate;
  return showAppSheet<void>(
    context,
    dismissible: !must,
    builder: (_) => PopScope(
      canPop: !must,
      child: _UpdateSheet(checkNow: checkNow),
    ),
  );
}

class _UpdateSheet extends StatefulWidget {
  const _UpdateSheet({required this.checkNow});

  final bool checkNow;

  @override
  State<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<_UpdateSheet>
    with SingleTickerProviderStateMixin {
  final _up = AppUpdate.instance;
  late final _spin = AnimationController(
      vsync: this, duration: const Duration(seconds: 6))
    ..repeat();
  bool _checking = false;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    if (widget.checkNow) _check();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _offline = false;
    });
    final ok = await _up.check(now: true);
    await CodePush.instance.check();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _offline = !ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final patch = CodePush.instance.ready && !_checking;
    final has = _up.hasUpdate && !_checking && !patch;
    final notes = patch ? _up.patchNotes(ar) : _up.notes(ar);
    final accent = has ? const Color(0xFFFF9F0A) : const Color(0xFF30D158);

    final title = _checking
        ? tr.updChecking
        : patch
            ? tr.updPatchReady
            : _up.mustUpdate
                ? tr.updMust
            : has
                ? tr.updNew
                : _offline
                    ? tr.updTitle
                    : tr.updLatest;

    return SheetSurface(
      footer: Row(
        children: [
          if (has && !_up.mustUpdate) ...[
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  _up.later();
                  Navigator.pop(context);
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.textPrimary,
                  side: BorderSide(color: p.border),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: const StadiumBorder(),
                ),
                child: Text(tr.updLater),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              onPressed: _checking
                  ? null
                  : patch
                      ? () {
                          HapticFeedback.mediumImpact();
                          CodePush.instance.restart();
                        }
                      : has
                      ? () {
                          HapticFeedback.mediumImpact();
                          AppLauncher.instance.openLink(_up.storeUrl);
                        }
                      : _check,
              style: FilledButton.styleFrom(
                backgroundColor: p.primary,
                foregroundColor: p.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: const StadiumBorder(),
              ),
              icon: Icon(
                  has
                      ? CupertinoIcons.arrow_down_circle_fill
                      : patch
                          ? CupertinoIcons.bolt_fill
                          : CupertinoIcons.arrow_clockwise,
                  size: 18),
              label: Text(
                  has
                      ? tr.updNow
                      : patch
                          ? tr.updRestart
                          : tr.updCheck,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetHeader(
            title: tr.updTitle,
            icon: CupertinoIcons.sparkles,
            subtitle: tr.updVersion('${_up.version} (${_up.build})'
                '${CodePush.instance.patch == null ? '' : ' · patch ${CodePush.instance.patch}'}'),
          ),
          const SizedBox(height: 18),
          // Sparkles turn slowly in a soft glowing circle.
          Center(
            child: AnimatedBuilder(
              animation: _spin,
              builder: (_, child) => Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [
                    accent.withValues(
                        alpha: 0.28 +
                            0.08 * math.sin(_spin.value * 4 * math.pi)),
                    accent.withValues(alpha: 0),
                  ]),
                ),
                alignment: Alignment.center,
                child: Transform.rotate(
                  angle: math.sin(_spin.value * 2 * math.pi) * 0.12,
                  child: child,
                ),
              ),
              child: Image.asset('assets/emoji/t_update.png', height: 80),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Text(
                title,
                key: ValueKey(title),
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              patch
                  ? tr.updPatchSub
                  : _up.mustUpdate
                  ? tr.updMustSub
                  : _offline
                      ? tr.updOffline
                      : has
                          ? 'v${_up.version} → build ${_up.latest}'
                          : tr.updLatestSub,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textSecondary, height: 1.4),
            ),
          ),
          if ((has || patch) && notes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.chip,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr.updWhatsNew,
                      style: TextStyle(
                          color: p.textPrimary, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(notes,
                      style: TextStyle(color: p.textSecondary, height: 1.45)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}
