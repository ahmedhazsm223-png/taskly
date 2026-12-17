import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/home/models/task_model.dart';

import 'photo_deck.dart';

String _size(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
}

/// Copies a picked file into the app's own folder and describes it.
Future<Attachment?> _keep(String sourcePath, String name) async {
  try {
    final dir = Directory(
        '${(await getApplicationDocumentsDirectory()).path}/attachments');
    await dir.create(recursive: true);
    final safe = name.replaceAll(RegExp(r'[^\w.\- ]'), '_');
    final target =
        File('${dir.path}/${DateTime.now().microsecondsSinceEpoch}_$safe');
    await File(sourcePath).copy(target.path);
    return Attachment(
      path: target.path,
      name: name,
      kind: Attachment.kindOf(name),
      bytes: await target.length(),
    );
  } catch (e) {
    debugPrint('Attachment copy failed: $e');
    return null;
  }
}

/// Photos open in a sheet as a stack of cards (all the task's photos,
/// starting at this one); videos and files open in the phone's own app.
Future<void> openAttachment(
  BuildContext context,
  Attachment a, {
  List<Attachment> all = const [],
}) async {
  if (!File(a.path).existsSync()) return;
  if (a.kind == AttachmentKind.image) {
    final photos = [
      for (final x in all.isEmpty ? [a] : all)
        if (x.kind == AttachmentKind.image && File(x.path).existsSync()) x,
    ];
    if (!photos.contains(a)) photos.insert(0, a);
    await showPhotoDeck(context, photos: photos, start: photos.indexOf(a));
    return;
  }
  await OpenFilex.open(a.path);
}

/// In the task editor: buttons to add, and the attached items.
class AttachmentsField extends StatefulWidget {
  const AttachmentsField({
    super.key,
    required this.items,
    required this.onChanged,
    this.onCopied,
  });

  final List<Attachment> items;
  final VoidCallback onChanged;

  /// Every new copy made (so unsaved ones can be deleted later).
  final ValueChanged<String>? onCopied;

  @override
  State<AttachmentsField> createState() => _AttachmentsFieldState();
}

class _AttachmentsFieldState extends State<AttachmentsField> {
  bool _busy = false;

  Future<void> _add(Future<List<(String, String)>> Function() pick) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picked = await pick();
      for (final (path, name) in picked) {
        final a = await _keep(path, name);
        if (a == null) continue;
        widget.onCopied?.call(a.path);
        widget.items.add(a);
      }
      if (picked.isNotEmpty) {
        HapticFeedback.lightImpact();
        widget.onChanged();
      }
    } catch (e) {
      // e.g. permission refused or picker closed in a strange way.
      debugPrint('Attach failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Photos are made smaller when added (longest side 1600 px, good
  // quality): about 300-500 KB each instead of 3-5 MB, still sharp.
  static const _maxSide = 1600.0;
  static const _quality = 82;

  Future<List<(String, String)>> _camera() async {
    final x = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: _quality,
        maxWidth: _maxSide,
        maxHeight: _maxSide);
    return x == null ? [] : [(x.path, x.name)];
  }

  Future<List<(String, String)>> _gallery() async {
    final xs =
        await ImagePicker().pickMultipleMedia(
            imageQuality: _quality, maxWidth: _maxSide, maxHeight: _maxSide);
    return [for (final x in xs) (x.path, x.name)];
  }

  Future<List<(String, String)>> _files() async {
    final r = await FilePicker.pickFiles(allowMultiple: true);
    if (r == null) return [];
    return [
      for (final f in r.files)
        if (f.path != null) (f.path!, f.name),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final items = widget.items;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _AddButton(
              icon: CupertinoIcons.camera_fill,
              label: tr.camera,
              onTap: () => _add(_camera),
            ),
            const SizedBox(width: 8),
            _AddButton(
              icon: CupertinoIcons.photo_on_rectangle,
              label: tr.photosVideos,
              onTap: () => _add(_gallery),
            ),
            const SizedBox(width: 8),
            _AddButton(
              icon: CupertinoIcons.paperclip,
              label: tr.file,
              onTap: () => _add(_files),
            ),
          ],
        ),
        if (_busy)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(
              minHeight: 3,
              color: p.primary,
              backgroundColor: p.chip,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        if (items.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final a in items)
                _Tile(
                  key: ValueKey(a.path),
                  attachment: a,
                  size: 92,
                  onTap: () => openAttachment(context, a, all: items),
                  onRemove: () {
                    items.remove(a);
                    widget.onChanged();
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: Material(
        color: p.chip,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              children: [
                Icon(icon, size: 20, color: p.textPrimary),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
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

/// On a task card: photos as a small stack of cards (tap to open the
/// photo deck), then up to 3 tiles for videos and files, then "+2".
class AttachmentStrip extends StatelessWidget {
  const AttachmentStrip({super.key, required this.items});

  final List<Attachment> items;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final photos = [
      for (final a in items)
        if (a.kind == AttachmentKind.image && File(a.path).existsSync()) a,
    ];
    final others = [
      for (final a in items)
        if (!photos.contains(a)) a,
    ];
    const max = 3;
    final shown = others.take(max).toList();
    return Wrap(
      spacing: 10,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (photos.length == 1)
          _Tile(
            attachment: photos.first,
            size: 48,
            onTap: () => openAttachment(context, photos.first, all: items),
          )
        else if (photos.length > 1)
          _PhotoPile(
            photos: photos,
            onTap: () => showPhotoDeck(context, photos: photos),
          ),
        for (final a in shown)
          _Tile(
            attachment: a,
            size: 48,
            onTap: () => openAttachment(context, a, all: items),
          ),
        if (others.length > max)
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.chip,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '+${others.length - max}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: p.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}

/// Up to 3 photos fanned out like a small hand of cards, with the count.
/// Pressing it spreads the cards a little more.
class _PhotoPile extends StatefulWidget {
  const _PhotoPile({required this.photos, required this.onTap});

  final List<Attachment> photos;
  final VoidCallback onTap;

  @override
  State<_PhotoPile> createState() => _PhotoPileState();
}

class _PhotoPileState extends State<_PhotoPile> {
  bool _down = false;

  static const double _size = 54;
  static const double _step = 20; // how far each back card shows

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final n = widget.photos.length;
    final cards = widget.photos.take(3).toList();
    final spread = _down ? 1.5 : 1.0;

    // Back cards first, the first photo on top.
    final layers = [
      for (var i = cards.length - 1; i >= 0; i--) i,
    ];

    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: SizedBox(
        width: _size + _step * (cards.length - 1) + 6,
        height: _size + 8,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final i in layers)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                left: _step * i * spread,
                top: 3,
                child: AnimatedRotation(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  turns: (i == 0 ? -0.015 : 0.03 * i) * spread,
                  child: Container(
                    width: _size,
                    height: _size,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: p.surface, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.22),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Image.file(
                        File(cards[i].path),
                        fit: BoxFit.cover,
                        cacheWidth: (_size * dpr).round(),
                        errorBuilder: (_, __, ___) =>
                            ColoredBox(color: p.chip),
                      ),
                    ),
                  ),
                ),
              ),
            // How many photos.
            // How many photos: on the front card, so the back ones show.
            PositionedDirectional(
              start: -4,
              bottom: -4,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: p.primary,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.surface, width: 2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(CupertinoIcons.photo_on_rectangle,
                        size: 10, color: p.onPrimary),
                    const SizedBox(width: 3),
                    Text(
                      '$n',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: p.onPrimary,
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

/// A square: the photo itself, a dark video tile with ▶, or a file icon
/// with its name and size.
class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.attachment,
    required this.size,
    required this.onTap,
    this.onRemove,
  });

  final Attachment attachment;
  final double size;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = attachment;
    final small = size < 60;
    final exists = File(a.path).existsSync();
    final dpr = MediaQuery.devicePixelRatioOf(context);

    Widget body;
    if (!exists) {
      body = Icon(CupertinoIcons.exclamationmark_triangle, color: p.textHint);
    } else if (a.kind == AttachmentKind.image) {
      body = Image.file(
        File(a.path),
        fit: BoxFit.cover,
        width: size,
        height: size,
        // Decode small: a thumbnail, not the full photo (saves memory).
        cacheWidth: (size * dpr).round(),
        errorBuilder: (_, __, ___) =>
            Icon(CupertinoIcons.photo, color: p.textHint),
      );
    } else if (a.kind == AttachmentKind.video) {
      body = Container(
        color: const Color(0xFF1E1E22),
        alignment: Alignment.center,
        child: Container(
          width: small ? 22 : 34,
          height: small ? 22 : 34,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.9),
            shape: BoxShape.circle,
          ),
          child: Icon(
            CupertinoIcons.play_fill,
            size: small ? 11 : 16,
            color: Colors.black,
          ),
        ),
      );
    } else {
      final ext =
          a.name.contains('.') ? a.name.split('.').last.toUpperCase() : 'FILE';
      body = Container(
        color: p.chip,
        padding: EdgeInsets.all(small ? 4 : 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(CupertinoIcons.doc_fill,
                size: small ? 18 : 26, color: p.textSecondary),
            const SizedBox(height: 2),
            Text(
              ext,
              maxLines: 1,
              style: TextStyle(
                fontSize: small ? 9 : 11,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
            ),
            if (!small) ...[
              Text(
                a.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: p.textSecondary),
              ),
              Text(
                _size(a.bytes),
                style: TextStyle(fontSize: 9, color: p.textHint),
              ),
            ],
          ],
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: exists ? onTap : null,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(small ? 12 : 16),
                child: body,
              ),
            ),
          ),
          if (onRemove != null)
            Positioned(
              top: -6,
              right: -6,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: p.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.surface, width: 2),
                  ),
                  child:
                      Icon(CupertinoIcons.xmark, size: 11, color: p.onPrimary),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
