import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:to_do_task/core/security/app_lock.dart';
import 'package:to_do_task/home/widgets/task_action.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/home/models/task_model.dart';

/// Full screen shown when an alarm task rings (also on the lock screen).
/// "Stop" silences it; "Mark as done" also finishes the task.
class AlarmPage extends StatefulWidget {
  const AlarmPage({
    super.key,
    required this.task,
    required this.onStop,
    required this.onDone,
  });

  final Task task;
  final VoidCallback onStop;
  final VoidCallback onDone;

  static Route<void> route({
    required Task task,
    required VoidCallback onStop,
    required VoidCallback onDone,
  }) =>
      PageRouteBuilder(
        settings: const RouteSettings(name: 'alarm'),
        fullscreenDialog: true,
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, __, ___) =>
            AlarmPage(task: task, onStop: onStop, onDone: onDone),
        transitionsBuilder: (_, a, __, child) => FadeTransition(
          opacity: a,
          child: ScaleTransition(
            scale: Tween(begin: 1.08, end: 1.0)
                .animate(CurvedAnimation(parent: a, curve: Curves.easeOut)),
            child: child,
          ),
        ),
      );

  @override
  State<AlarmPage> createState() => _AlarmPageState();
}

class _AlarmPageState extends State<AlarmPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact();
    // No password for a ringing alarm (or its "open app" button).
    AppLock.instance.setAlarmOnTop(true);
  }

  @override
  void dispose() {
    AppLock.instance.setAlarmOnTop(false);
    _pulse.dispose();
    super.dispose();
  }

  void _close(VoidCallback action) {
    HapticFeedback.mediumImpact();
    action();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    final locale = Localizations.localeOf(context).languageCode;
    final now = DateTime.now();
    const bg = Color(0xFF0E0E10);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 40, 28, 28),
          child: Column(
            children: [
              Text(
                DateFormat.jm(locale).format(now),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 64,
                  fontWeight: FontWeight.w200,
                  letterSpacing: -2,
                ),
              ),
              Text(
                DateFormat.MMMMEEEEd(locale).format(now),
                style: const TextStyle(color: Colors.white54, fontSize: 16),
              ),
              const Spacer(),
              // Ringing bell with waves going out.
              SizedBox(
                width: 230,
                height: 230,
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, __) => Stack(
                    alignment: Alignment.center,
                    children: [
                      for (var k = 0; k < 3; k++)
                        _Wave(progress: (_pulse.value + k / 3) % 1),
                      Transform.rotate(
                        // Little shake, like a ringing bell.
                        angle: 0.18 *
                            (Curves.easeInOut
                                    .transform((_pulse.value * 6) % 1) -
                                0.5),
                        child: Container(
                          width: 110,
                          height: 110,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(CupertinoIcons.alarm_fill,
                              size: 52, color: bg),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 30),
              Text(
                tr.alarmNow,
                style: const TextStyle(color: Colors.white54, fontSize: 15),
              ),
              const SizedBox(height: 8),
              Text(
                widget.task.title,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              if (widget.task.notes.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  widget.task.notes,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white60, fontSize: 14),
                ),
              ],
              const Spacer(),
              // "Call Dr. Ahmed" etc.: stops the alarm and opens it.
              if (widget.task.action != null) ...[
                SizedBox(
                  width: double.infinity,
                  child: GestureDetector(
                    onTap: () => _close(() {
                      widget.onStop();
                      runTaskAction(context, widget.task.action!);
                    }),
                    child: AbsorbPointer(
                      child: Center(
                        child: TaskActionButton(
                            action: widget.task.action!, big: true),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _close(widget.onDone),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(tr.markDone),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: bg,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => _close(widget.onStop),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white30),
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                  child: Text(tr.stop),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Wave extends StatelessWidget {
  const _Wave({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final size = 110 + 120 * progress;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35 * (1 - progress)),
          width: 2,
        ),
      ),
    );
  }
}
