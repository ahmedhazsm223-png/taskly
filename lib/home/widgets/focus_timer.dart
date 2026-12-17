import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';
import 'package:to_do_task/home/models/task_model.dart';

/// Focus timer: pick one of [tasks], choose 15 / 25 / 45 minutes, and a big
/// ring counts down. [onDone] marks the chosen task as finished.
class FocusTimer extends StatefulWidget {
  const FocusTimer({
    super.key,
    required this.tasks,
    required this.onDone,
    this.onSession,
  });

  /// A session ran to the end: its minutes and the chosen task.
  final void Function(int minutes, Task? task)? onSession;

  final List<Task> tasks;
  final ValueChanged<Task> onDone;

  @override
  State<FocusTimer> createState() => _FocusTimerState();
}

class _FocusTimerState extends State<FocusTimer> {
  static const _choices = [15, 25, 45];

  int _minutes = 25;
  String? _taskId;

  /// 0 → 1 over the chosen minutes. Ticks once a second (light on the
  /// battery, unlike a 60-frames-a-second animation).
  late _Countdown _timer = _newTimer();

  _Countdown _newTimer() =>
      _Countdown(Duration(minutes: _minutes), onFinished: _onFinished);

  bool get _running => _timer.isAnimating;
  bool get _finished => _timer.isCompleted;

  /// True after Play was pressed once (until reset).
  bool _started = false;

  Task? get _task {
    for (final t in widget.tasks) {
      if (t.id == _taskId) return t;
    }
    return widget.tasks.isEmpty ? null : widget.tasks.first;
  }

  void _onFinished() {
    widget.onSession?.call(_minutes, _task);
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(FocusTimer old) {
    super.didUpdateWidget(old);
    // The chosen task was finished somewhere: move on and start fresh.
    if (_taskId != null && !widget.tasks.any((t) => t.id == _taskId)) {
      _taskId = null;
      _reset();
    }
  }

  @override
  void dispose() {
    _timer.dispose();
    super.dispose();
  }

  void _playPause() {
    HapticFeedback.selectionClick();
    setState(() {
      if (_running) {
        _timer.stop();
      } else {
        if (_finished) _timer.value = 0;
        _started = true;
        _timer.forward();
      }
    });
  }

  void _reset() {
    _timer.stop();
    _timer.value = 0;
    _started = false;
    if (mounted) setState(() {});
  }

  void _setMinutes(int m) {
    if (m == _minutes) return;
    HapticFeedback.selectionClick();
    setState(() {
      _minutes = m;
      _timer.dispose();
      _timer = _newTimer();
    });
  }

  /// Bottom sheet with a wheel: 1 to 180 minutes.
  Future<void> _pickCustom() async {
    final p = context.palette;
    final tr = context.tr;
    var chosen = _minutes;
    final ok = await showAppSheet<bool>(
      context,
      builder: (ctx) => SheetSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(title: tr.customTime, icon: CupertinoIcons.timer),
            const SizedBox(height: 8),
            SizedBox(
              height: 200,
              child: CupertinoPicker(
                itemExtent: 48,
                scrollController:
                    FixedExtentScrollController(initialItem: _minutes - 1),
                selectionOverlay: Container(
                  // Drawn on top of the numbers: keep it see-through.
                  decoration: BoxDecoration(
                    color: p.textPrimary.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: p.textPrimary.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                onSelectedItemChanged: (i) {
                  HapticFeedback.selectionClick();
                  chosen = i + 1;
                },
                children: [
                  for (var m = 1; m <= 180; m++)
                    Center(
                      child: Text(
                        tr.minutes(m),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: p.primary,
                foregroundColor: p.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: const StadiumBorder(),
              ),
              child: Text(
                tr.setTime,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) _setMinutes(chosen);
  }

  void _pick(Task t) {
    if (t.id == _task?.id) return;
    HapticFeedback.selectionClick();
    setState(() => _taskId = t.id);
    _reset();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final task = _task;
    if (task == null) return const SizedBox.shrink();

    return Column(
      children: [
        // Today's tasks as chips; the chosen one is filled.
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: widget.tasks.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final t = widget.tasks[i];
              final on = t.id == task.id;
              return GestureDetector(
                onTap: () => _pick(t),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: on ? p.primary : p.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: on ? p.primary : p.border),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 180),
                    child: Text(
                      t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: on ? p.onPrimary : p.textPrimary,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        // 15 · 25 · 45 · your own time: one bar, equal parts, always fits.
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              for (final m in _choices)
                _TimeOption(
                  label: tr.minutes(m),
                  selected: m == _minutes,
                  enabled: !_started,
                  onTap: () => _setMinutes(m),
                ),
              // Shows the chosen time once you pick your own.
              _TimeOption(
                label: _choices.contains(_minutes)
                    ? tr.custom
                    : tr.minutes(_minutes),
                icon: CupertinoIcons.slider_horizontal_3,
                selected: !_choices.contains(_minutes),
                enabled: !_started,
                onTap: _pickCustom,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // The ring, as big as the free space allows.
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final size =
                  math.min(math.min(box.maxWidth, box.maxHeight), 300.0);
              return Center(
                child: AnimatedBuilder(
                  animation: _timer,
                  builder: (context, _) => _ring(size, task),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        // Reset · Play/Pause · Done
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _SmallButton(
              icon: CupertinoIcons.arrow_counterclockwise,
              onTap: _started ? _reset : null,
            ),
            const SizedBox(width: 26),
            GestureDetector(
              onTap: _playPause,
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: p.primary,
                  shape: BoxShape.circle,
                  boxShadow: p.shadow,
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (c, a) =>
                      ScaleTransition(scale: a, child: c),
                  child: Icon(
                    _running
                        ? CupertinoIcons.pause_fill
                        : CupertinoIcons.play_fill,
                    key: ValueKey(_running),
                    color: p.onPrimary,
                    size: 32,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 26),
            _SmallButton(
              icon: CupertinoIcons.checkmark_alt,
              highlight: _finished,
              onTap: () {
                HapticFeedback.mediumImpact();
                widget.onDone(task);
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _ring(double size, Task task) {
    final p = context.palette;
    final tr = context.tr;
    final left = _timer.duration * (1 - _timer.value);
    final mm = left.inMinutes.toString().padLeft(2, '0');
    final ss = (left.inSeconds % 60).toString().padLeft(2, '0');
    final label = _finished
        ? tr.timeUp
        : _running
            ? tr.focusing
            : _started
                ? tr.paused
                : tr.focusPick;

    return Transform.scale(
      scale: 1,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RingPainter(
            value: _timer.value,
            track: p.chip,
            fill: p.primary,
            glow: _running ? 1 : 0,
          ),
          child: Padding(
            padding: EdgeInsets.all(size * 0.16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    label,
                    key: ValueKey(label),
                    style: TextStyle(fontSize: 13, color: p.textSecondary),
                  ),
                ),
                FittedBox(
                  child: Text(
                    '$mm:$ss',
                    style: TextStyle(
                      fontSize: 60,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.5,
                      color: p.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Text(
                  task.title,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.icon,
    required this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          color: highlight ? p.primary : p.surface,
          shape: BoxShape.circle,
          border: Border.all(color: highlight ? p.primary : p.border),
        ),
        child: Icon(
          icon,
          size: 22,
          color: highlight
              ? p.onPrimary
              : onTap == null
                  ? p.textHint
                  : p.textPrimary,
        ),
      ),
    );
  }
}

/// Track circle, the used part as a thick arc, a dot at its end, and small
/// tick marks around like a clock.
class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.track,
    required this.fill,
    required this.glow,
  });

  final double value;
  final Color track;
  final Color fill;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final stroke = size.width * 0.05;
    final r = size.width / 2 - stroke;

    // 60 ticks, every 5th one longer.
    final tick = Paint()
      ..color = track
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 60; i++) {
      final a = i / 60 * 2 * math.pi - math.pi / 2;
      final long = i % 5 == 0;
      final inner = r - stroke - (long ? 12 : 7);
      final outer = r - stroke - 3;
      canvas.drawLine(
        c + Offset(math.cos(a), math.sin(a)) * inner,
        c + Offset(math.cos(a), math.sin(a)) * outer,
        tick,
      );
    }

    // Track.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (value <= 0) return;

    // Used time.
    final sweep = 2 * math.pi * value;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = fill
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );

    // Glowing dot at the end.
    final end = c +
        Offset(math.cos(sweep - math.pi / 2), math.sin(sweep - math.pi / 2)) *
            r;
    canvas.drawCircle(end, stroke * (0.9 + 0.5 * glow),
        Paint()..color = fill.withValues(alpha: 0.18));
    canvas.drawCircle(end, stroke * 0.75, Paint()..color = fill);
    canvas.drawCircle(end, stroke * 0.3, Paint()..color = track);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.glow != glow ||
      old.track != track ||
      old.fill != fill;
}

/// One part of the time bar.
class _TimeOption extends StatelessWidget {
  const _TimeOption({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = selected
        ? p.onPrimary
        : enabled
            ? p.textSecondary
            : p.textHint;
    return Expanded(
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          height: 38,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? p.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 14, color: color),
                  const SizedBox(width: 4),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A countdown that remembers *when* it ends, so it stays right even if the
/// phone sleeps or the app is in the background.
class _Countdown extends ChangeNotifier {
  _Countdown(this.duration, {required this.onFinished});

  final Duration duration;
  final VoidCallback onFinished;

  Timer? _tick;
  DateTime? _endsAt;
  Duration _left = Duration.zero;
  bool _done = false;

  bool get isAnimating => _tick != null;
  bool get isCompleted => _done;

  /// 0 at the start, 1 at the end.
  double get value {
    final left =
        _endsAt?.difference(DateTime.now()) ?? (_started ? _left : duration);
    final v = 1 - left.inMilliseconds / duration.inMilliseconds;
    return v.clamp(0.0, 1.0);
  }

  bool get _started => _left != Duration.zero || _done;

  set value(double v) {
    stop();
    _done = false;
    _left = v == 0 ? Duration.zero : duration * (1 - v);
    notifyListeners();
  }

  void forward() {
    if (_tick != null) return;
    final left = _left == Duration.zero ? duration : _left;
    _endsAt = DateTime.now().add(left);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (DateTime.now().isAfter(_endsAt!)) {
        _tick?.cancel();
        _tick = null;
        _endsAt = null;
        _left = Duration.zero;
        _done = true;
        notifyListeners();
        onFinished();
      } else {
        notifyListeners();
      }
    });
    notifyListeners();
  }

  void stop() {
    if (_endsAt != null) _left = _endsAt!.difference(DateTime.now());
    _tick?.cancel();
    _tick = null;
    _endsAt = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}
