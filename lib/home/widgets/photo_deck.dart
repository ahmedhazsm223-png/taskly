import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';
import 'package:to_do_task/home/models/task_model.dart';
import 'package:to_do_task/home/widgets/share_task.dart';

/// Opens a sheet with the task's photos as a stack of cards.
/// Swipe left or right for the next photo, tap one to zoom.
Future<void> showPhotoDeck(
  BuildContext context, {
  required List<Attachment> photos,
  int start = 0,
}) {
  return showAppSheet<void>(
    context,
    builder: (_) => SheetSurface(
      child: _PhotoDeck(photos: photos, start: start),
    ),
  );
}

Future<void> _share(BuildContext context, Attachment a) =>
    shareFiles(context, paths: [a.path]);

class _PhotoDeck extends StatefulWidget {
  const _PhotoDeck({required this.photos, required this.start});

  final List<Attachment> photos;
  final int start;

  @override
  State<_PhotoDeck> createState() => _PhotoDeckState();
}

class _PhotoDeckState extends State<_PhotoDeck>
    with SingleTickerProviderStateMixin {
  static const _maxBehind = 2;

  late int _front = widget.start;
  double _dx = 0;

  /// Select mode: tap photos below to pick many, then share them at once.
  bool _selecting = false;
  final Set<int> _picked = {};

  void _toggleSelect() {
    HapticFeedback.selectionClick();
    setState(() {
      _selecting = !_selecting;
      _picked
        ..clear()
        ..addAll(_selecting ? {_front} : {});
    });
  }

  void _togglePick(int i) {
    HapticFeedback.selectionClick();
    setState(() => _picked.contains(i) ? _picked.remove(i) : _picked.add(i));
  }

  Future<void> _sharePicked(BuildContext ctx) async {
    final paths = [
      for (var i = 0; i < _n; i++)
        if (_picked.contains(i)) widget.photos[i].path,
    ];
    if (paths.isEmpty) return;
    await shareFiles(ctx, paths: paths);
  }
  late final AnimationController _fly = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  int get _n => widget.photos.length;

  @override
  void dispose() {
    _fly.dispose();
    super.dispose();
  }

  /// [dir] 1 = next (card flies left), -1 = previous (flies right).
  Future<void> _go(int dir) async {
    if (_n < 2 || _fly.isAnimating) {
      setState(() => _dx = 0);
      return;
    }
    HapticFeedback.selectionClick();
    final from = _dx;
    final to = dir > 0 ? -520.0 : 520.0;
    void tick() => setState(
        () => _dx = from + (to - from) * Curves.easeIn.transform(_fly.value));
    _fly
      ..value = 0
      ..addListener(tick);
    await _fly.forward();
    _fly.removeListener(tick);
    if (!mounted) return;
    setState(() {
      _front = (_front + dir) % _n;
      if (_front < 0) _front += _n;
      _dx = 0;
    });
  }

  void _zoom() {
    Navigator.of(context).push(PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, __, ___) =>
          PhotoViewer(photos: widget.photos, start: _front),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween(begin: 0.92, end: 1.0).animate(
              CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final screen = MediaQuery.sizeOf(context);
    final cardH = math.min(screen.height * 0.46, 440.0);
    final behind = math.min(_maxBehind, _n - 1);
    // How far the front card is pulled: back cards move up as it goes.
    final pull = (_dx.abs() / 220).clamp(0.0, 1.0);
    final current = widget.photos[_front];

    final order = [
      for (var d = behind; d >= 0; d--) (depth: d, index: (_front + d) % _n),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: tr.photos,
          icon: CupertinoIcons.photo_on_rectangle,
          subtitle: _n > 1 ? '${_front + 1} / $_n' : current.name,
        ),
        const SizedBox(height: 22),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _zoom,
          onHorizontalDragUpdate: (d) => setState(() => _dx += d.delta.dx),
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (_dx < -90 || v < -700) {
              _go(1);
            } else if (_dx > 90 || v > 700) {
              _go(-1);
            } else {
              setState(() => _dx = 0);
            }
          },
          child: SizedBox(
            height: cardH + behind * 16 + 10,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                for (final c in order) _cardAt(c.depth, c.index, cardH, pull),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (_n > 1) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < math.min(_n, 10); i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _front % 10 ? 20 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: i == _front % 10 ? p.primary : p.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          child: _selecting
              ? _thumbStrip(p)
              : Text(
                  _n > 1 ? tr.photosHint : tr.tapToZoom,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
        ),
        const SizedBox(height: 18),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: _selecting
              ? Row(
                  key: const ValueKey('sel'),
                  children: [
                    Expanded(
                      flex: 3,
                      child: Builder(
                        builder: (bctx) => _DeckButton(
                          icon: CupertinoIcons.share,
                          label: tr.shareN(_picked.length),
                          filled: _picked.isNotEmpty,
                          onTap: () => _sharePicked(bctx),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: _DeckButton(
                        icon: _picked.length == _n
                            ? CupertinoIcons.xmark
                            : CupertinoIcons.checkmark_circle,
                        label: _picked.length == _n
                            ? tr.cancel2
                            : tr.selectAll,
                        onTap: () {
                          if (_picked.length == _n) return _toggleSelect();
                          HapticFeedback.selectionClick();
                          setState(() => _picked
                              .addAll([for (var i = 0; i < _n; i++) i]));
                        },
                      ),
                    ),
                  ],
                )
              : Row(
                  key: const ValueKey('one'),
                  children: [
                    Expanded(
                      child: Builder(
                        builder: (bctx) => _DeckButton(
                          icon: CupertinoIcons.share,
                          label: tr.share,
                          filled: true,
                          onTap: () => _share(bctx, current),
                        ),
                      ),
                    ),
                    if (_n > 1) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DeckButton(
                          icon: CupertinoIcons.checkmark_circle,
                          label: tr.select,
                          onTap: _toggleSelect,
                        ),
                      ),
                    ],
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DeckButton(
                        icon: CupertinoIcons.arrow_up_right_square,
                        label: tr.open,
                        onTap: () => OpenFilex.open(current.path),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  /// Small photos with a check circle; tap to pick or unpick.
  Widget _thumbStrip(AppPalette p) {
    return SizedBox(
      height: 74,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 4),
        itemCount: _n,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final on = _picked.contains(i);
          return GestureDetector(
            onTap: () => _togglePick(i),
            child: AnimatedScale(
              scale: on ? 1 : 0.9,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              child: Stack(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 66,
                    height: 66,
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: on ? p.primary : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Opacity(
                        opacity: on ? 1 : 0.55,
                        child: Image.file(
                          File(widget.photos[i].path),
                          fit: BoxFit.cover,
                          cacheWidth: 180,
                          errorBuilder: (_, __, ___) =>
                              ColoredBox(color: p.chip),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 5,
                    right: 5,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: on ? p.primary : Colors.black38,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: on
                          ? Icon(Icons.check, size: 13, color: p.onPrimary)
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _cardAt(int depth, int index, double cardH, double pull) {
    // A back card moves toward the front while the front card is pulled.
    final d = depth == 0 ? 0.0 : depth - pull;
    final front = depth == 0;
    final lean =
        front ? _dx / 900 : (depth.isOdd ? -0.045 : 0.035) * (d / depth);
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: cardH,
      child: Transform.translate(
        offset: Offset(front ? _dx : 0, -16 * d),
        child: Transform.rotate(
          angle: lean,
          child: Transform.scale(
            scale: 1 - 0.06 * d,
            child: _PhotoCard(
              key: ValueKey(widget.photos[index].path),
              photo: widget.photos[index],
              dim: front ? 0 : 0.12 + 0.08 * d,
            ),
          ),
        ),
      ),
    );
  }
}

/// One photo with big round corners, a soft shadow and a thin white edge.
class _PhotoCard extends StatelessWidget {
  const _PhotoCard({super.key, required this.photo, required this.dim});

  final Attachment photo;
  final double dim;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final w = MediaQuery.sizeOf(context).width;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.5 : 0.18),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: p.chip),
            Image.file(
              File(photo.path),
              fit: BoxFit.cover,
              cacheWidth: (w * dpr).round(),
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => Icon(
                CupertinoIcons.photo,
                size: 40,
                color: p.textHint,
              ),
            ),
            // Back cards are a bit darker, so the front one stands out.
            if (dim > 0) ColoredBox(color: Colors.black.withValues(alpha: dim)),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: Colors.white.withValues(alpha: dark ? 0.12 : 0.6),
                  width: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeckButton extends StatelessWidget {
  const _DeckButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = filled ? p.onPrimary : p.textPrimary;
    return Material(
      color: filled ? p.primary : p.chip,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700, color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full screen: swipe between photos, pinch to zoom, swipe down to close.
class PhotoViewer extends StatefulWidget {
  const PhotoViewer({super.key, required this.photos, this.start = 0});

  final List<Attachment> photos;
  final int start;

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final PageController _pages = PageController(initialPage: widget.start);
  late int _index = widget.start;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.photos.length;
    final current = widget.photos[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      // Full screen: without this the Stack is only as tall as the top bar,
      // and the photo gets squeezed up there.
      body: SizedBox.expand(
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onVerticalDragEnd: (d) {
                  if ((d.primaryVelocity ?? 0) > 500) Navigator.pop(context);
                },
                child: PageView.builder(
                  controller: _pages,
                  itemCount: n,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) => InteractiveViewer(
                    maxScale: 5,
                    child: SizedBox.expand(
                      child: Image.file(
                        File(widget.photos[i].path),
                        // Fill the screen (small photos grow), keep the shape.
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                          CupertinoIcons.photo,
                          color: Colors.white54,
                          size: 48,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _RoundButton(
                      icon: CupertinoIcons.xmark,
                      onTap: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        n > 1 ? '${_index + 1} / $n' : current.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Builder(
                      builder: (bctx) => _RoundButton(
                        icon: CupertinoIcons.share,
                        onTap: () => _share(bctx, current),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      style: IconButton.styleFrom(backgroundColor: Colors.white24),
      onPressed: onTap,
      icon: Icon(icon, color: Colors.white, size: 18),
    );
  }
}
