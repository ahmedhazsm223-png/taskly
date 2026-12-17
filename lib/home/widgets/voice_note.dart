import 'dart:async';
import 'dart:io';

import 'package:audio_waveforms/audio_waveforms.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/home/models/task_model.dart';

String _clock(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// In the task editor: record a voice note (with a live wave), then play
/// it back or delete it.
class VoiceNoteField extends StatefulWidget {
  const VoiceNoteField({
    super.key,
    required this.value,
    required this.onChanged,
    this.onRecorded,
  });

  final VoiceNote? value;
  final ValueChanged<VoiceNote?> onChanged;

  /// Every new file that gets recorded (so unsaved ones can be cleaned up).
  final ValueChanged<String>? onRecorded;

  @override
  State<VoiceNoteField> createState() => _VoiceNoteFieldState();
}

class _VoiceNoteFieldState extends State<VoiceNoteField>
    with SingleTickerProviderStateMixin {
  final _recorder = RecorderController();
  // Made in initState (not lazily), so dispose never creates it.
  late final AnimationController _blink;
  bool _recording = false;
  bool _denied = false;
  Duration _elapsed = Duration.zero;
  StreamSubscription<Duration>? _time;

  @override
  void initState() {
    super.initState();
    _blink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _time = _recorder.onCurrentDuration.listen((d) {
      if (mounted) setState(() => _elapsed = d);
    });
  }

  @override
  void dispose() {
    _time?.cancel();
    if (_recording) _recorder.stop();
    _recorder.dispose();
    _blink.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!await _recorder.checkPermission()) {
      setState(() => _denied = true);
      return;
    }
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}'
        '/voice');
    await dir.create(recursive: true);
    final path = '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.m4a';
    HapticFeedback.mediumImpact();
    try {
      await _recorder.record(path: path);
    } catch (_) {
      // The microphone is busy or missing: show the hint instead.
      if (mounted) setState(() => _denied = true);
      return;
    }
    if (!mounted) return;
    _blink.repeat(reverse: true);
    setState(() {
      _recording = true;
      _denied = false;
      _elapsed = Duration.zero;
    });
  }

  /// [keep] = false throws the recording away (the × button).
  Future<void> _stop({required bool keep}) async {
    final elapsed = _elapsed;
    String? saved;
    try {
      saved = await _recorder.stop();
    } catch (_) {
      saved = null;
    }
    _blink.stop();
    if (!mounted) return;
    setState(() => _recording = false);
    final path = saved;
    if (path == null) return;
    widget.onRecorded?.call(path);
    if (!keep) {
      unawaited(File(path).delete().catchError((_) => File(path)));
      return;
    }
    HapticFeedback.lightImpact();
    final ms = _recorder.recordedDuration.inMilliseconds;
    widget.onChanged(
      VoiceNote(path: path, ms: ms > 0 ? ms : elapsed.inMilliseconds),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;

    final Widget child;
    if (_recording) {
      child = Row(
        key: const ValueKey('rec'),
        children: [
          FadeTransition(
            opacity: Tween(begin: 0.25, end: 1.0).animate(_blink),
            child: const CircleAvatar(
              radius: 5,
              backgroundColor: Colors.redAccent,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _clock(_elapsed),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 8),
          // The live wave: grows from the right as you speak.
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) => AudioWaveforms(
                size: Size(box.maxWidth, 40),
                recorderController: _recorder,
                waveStyle: WaveStyle(
                  waveColor: p.textPrimary,
                  showMiddleLine: false,
                  extendWaveform: true,
                  spacing: 5,
                  waveThickness: 3,
                  scaleFactor: 60,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
          ),
          _RoundIcon(
            icon: CupertinoIcons.xmark,
            onTap: () => _stop(keep: false),
            color: p.textSecondary,
          ),
          const SizedBox(width: 6),
          _RoundIcon(
            icon: CupertinoIcons.stop_fill,
            onTap: () => _stop(keep: true),
            filled: true,
          ),
        ],
      );
    } else if (widget.value != null) {
      child = Row(
        key: ValueKey(widget.value!.path),
        children: [
          Expanded(child: VoicePlayer(note: widget.value!)),
          const SizedBox(width: 4),
          _RoundIcon(
            icon: CupertinoIcons.trash,
            onTap: () => widget.onChanged(null),
            color: p.textSecondary,
          ),
        ],
      );
    } else {
      child = InkWell(
        key: const ValueKey('idle'),
        borderRadius: BorderRadius.circular(14),
        onTap: _start,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              _RoundIcon(icon: CupertinoIcons.mic_fill, onTap: _start),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _denied ? tr.micDenied : tr.recordVoice,
                  style: TextStyle(
                    color: _denied ? Colors.redAccent : p.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        color: p.chip,
        borderRadius: BorderRadius.circular(18),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: child,
        ),
      ),
    );
  }
}

/// Play / pause button, the sound wave (tap or drag it to jump), and the
/// time. Used in the editor and on task cards.
class VoicePlayer extends StatefulWidget {
  const VoicePlayer({super.key, required this.note, this.compact = false});

  final VoiceNote note;

  /// Smaller version for task cards.
  final bool compact;

  @override
  State<VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<VoicePlayer> {
  final _player = PlayerController();
  final List<StreamSubscription<dynamic>> _subs = [];
  bool _ready = false;
  bool _missing = false;
  int _position = 0;

  @override
  void initState() {
    super.initState();
    _subs
      ..add(_player.onPlayerStateChanged.listen((_) {
        if (mounted) setState(() {});
      }))
      ..add(_player.onCurrentDurationChanged.listen((ms) {
        if (mounted) setState(() => _position = ms);
      }))
      ..add(_player.onCompletion.listen((_) {
        if (mounted) setState(() => _position = 0);
      }));
    // On task cards the player opens only when ▶ is pressed, so a long
    // list doesn't load many audio files at once.
    if (!widget.compact) _prepare();
  }

  Future<void> _prepare() async {
    if (_ready) return;
    if (!File(widget.note.path).existsSync()) {
      setState(() => _missing = true);
      return;
    }
    try {
      await _player.preparePlayer(
        path: widget.note.path,
        noOfSamples: widget.compact ? 36 : 48,
      );
      await _player.setFinishMode(finishMode: FinishMode.pause);
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      if (mounted) setState(() => _missing = true);
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (!_ready) await _prepare();
    if (!_ready) return;
    HapticFeedback.selectionClick();
    if (_player.playerState.isPlaying) {
      await _player.pausePlayer();
    } else {
      await _player.startPlayer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final playing = _player.playerState.isPlaying;
    final total = Duration(milliseconds: widget.note.ms);
    final shown =
        playing || _position > 0 ? Duration(milliseconds: _position) : total;
    final h = widget.compact ? 28.0 : 38.0;

    return Row(
      children: [
        _RoundIcon(
          icon: playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
          onTap: _missing ? null : _toggle,
          filled: true,
          size: widget.compact ? 32 : 38,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _missing
              ? Icon(CupertinoIcons.waveform, color: p.textHint)
              : !_ready
                  ? _StillWave(seed: widget.note.path.hashCode, height: h)
                  : LayoutBuilder(
                      builder: (_, box) => AudioFileWaveforms(
                        size: Size(box.maxWidth, h),
                        playerController: _player,
                        waveformType: WaveformType.fitWidth,
                        playerWaveStyle: PlayerWaveStyle(
                          fixedWaveColor: p.textHint,
                          liveWaveColor: p.textPrimary,
                          showSeekLine: false,
                          spacing: widget.compact ? 5 : 6,
                          waveThickness: widget.compact ? 2.5 : 3,
                          scaleFactor: widget.compact ? 70 : 100,
                        ),
                      ),
                    ),
        ),
        const SizedBox(width: 10),
        Text(
          _clock(shown),
          style: TextStyle(
            fontSize: widget.compact ? 12 : 13,
            fontWeight: FontWeight.w600,
            color: p.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.icon,
    required this.onTap,
    this.filled = false,
    this.color,
    this.size = 38,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool filled;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: filled ? p.primary : p.surface,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: size * 0.45,
          color: filled ? p.onPrimary : (color ?? p.textPrimary),
        ),
      ),
    );
  }
}

/// A light, drawn-only wave shown before the audio is loaded.
class _StillWave extends StatelessWidget {
  const _StillWave({required this.seed, required this.height});

  final int seed;
  final double height;

  @override
  Widget build(BuildContext context) {
    final color = context.palette.textHint;
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (_, box) {
          final n = (box.maxWidth / 5).floor().clamp(1, 60);
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < n; i++)
                Container(
                  width: 2.5,
                  // Same shape every time for the same recording.
                  height: height *
                      (0.2 +
                          0.7 *
                              (((seed >> (i % 24)) ^ (i * 7919)) % 100) /
                              100),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
