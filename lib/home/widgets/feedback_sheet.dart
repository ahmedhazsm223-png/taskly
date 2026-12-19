
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';

/// "Send feedback": a complaint, a bug, an idea or praise, how you feel
/// (5 faces), your message, an optional screenshot and contact. It goes to
/// Firebase (Firestore → feedback) for the developer to read.
Future<void> showFeedbackSheet(BuildContext context) {
  AppFirebase.instance.screen('feedback');
  FocusManager.instance.primaryFocus?.unfocus();
  return showAppSheet<void>(context, builder: (_) => const _FeedbackSheet());
}

class _FeedbackSheet extends StatefulWidget {
  const _FeedbackSheet();

  @override
  State<_FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<_FeedbackSheet> {
  final _message = TextEditingController();
  final _contact = TextEditingController();
  String _kind = 'complaint';
  int _mood = 2; // 0 angry … 4 love
  Uint8List? _photo;
  bool _sending = false;
  bool _sent = false;
  String? _error;

  static const _faces = ['😡', '😕', '😐', '🙂', '😍'];

  @override
  void initState() {
    super.initState();
    _message.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _message.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    FocusManager.instance.primaryFocus?.unfocus();
    // Small and light, so it fits inside the message.
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 720,
      maxHeight: 1280,
      imageQuality: 55,
    );
    if (x == null) return;
    final bytes = await x.readAsBytes();
    if (!mounted) return;
    setState(() => _photo = bytes.length <= 420000 ? bytes : null);
    if (bytes.length > 420000) {
      setState(() => _error = context.tr.feedbackPhotoBig);
    }
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.isEmpty || _sending) return;
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.mediumImpact();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await AppFirebase.instance.sendFeedback(
        kind: _kind,
        mood: _mood + 1,
        message: text,
        contact: _contact.text.trim(),
        photo: _photo,
        lang: context.tr.isAr ? 'ar' : 'en',
      );
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() => _sent = true);
      await Future<void>.delayed(const Duration(milliseconds: 1800));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = context.tr.feedbackFailed);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final kinds = [
      ('complaint', '😤', tr.fbComplaint),
      ('bug', '🐞', tr.fbBug),
      ('idea', '💡', tr.fbIdea),
      ('praise', '💖', tr.fbPraise),
    ];

    InputDecoration box(String hint, IconData? icon) => InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: p.textHint),
          prefixIcon: icon == null
              ? null
              : Icon(icon, size: 18, color: p.textSecondary),
          filled: true,
          fillColor: p.chip,
          counterText: '',
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        );

    return SheetSurface(
      footer: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _sent
            ? const SizedBox(height: 52, key: ValueKey('sent'))
            : SizedBox(
                key: const ValueKey('send'),
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed:
                      _message.text.trim().isEmpty || _sending ? null : _send,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.primary,
                    foregroundColor: p.onPrimary,
                    disabledBackgroundColor: p.chip,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: const StadiumBorder(),
                  ),
                  icon: _sending
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: p.onPrimary),
                        )
                      : const Icon(CupertinoIcons.paperplane_fill, size: 18),
                  label: Text(
                    tr.fbSend,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
              ),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        child: _sent
            ? const _Thanks(key: ValueKey('thanks'))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SheetHeader(
                    title: tr.fbTitle,
                    icon: CupertinoIcons.chat_bubble_2,
                    subtitle: tr.fbSubtitle,
                  ),
                  const SizedBox(height: 18),
                  // Complaint / Bug / Idea / Praise
                  Row(
                    children: [
                      for (final (i, (id, emoji, name)) in kinds.indexed) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _KindCard(
                            emoji: emoji,
                            label: name,
                            selected: _kind == id,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _kind = id);
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(tr.fbMood,
                      style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  // Five faces: the chosen one grows.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var i = 0; i < _faces.length; i++)
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _mood = i);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOutBack,
                            width: 56,
                            height: 56,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _mood == i ? p.chip : Colors.transparent,
                              shape: BoxShape.circle,
                            ),
                            child: AnimatedScale(
                              scale: _mood == i ? 1.25 : 0.85,
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOutBack,
                              child: AnimatedOpacity(
                                opacity: _mood == i ? 1 : 0.45,
                                duration: const Duration(milliseconds: 200),
                                child: Text(_faces[i],
                                    style: const TextStyle(fontSize: 28)),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _message,
                    minLines: 4,
                    maxLines: 8,
                    maxLength: 2000,
                    textCapitalization: TextCapitalization.sentences,
                    style: TextStyle(color: p.textPrimary, fontSize: 15),
                    decoration: box(tr.fbMessageHint, null),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _contact,
                    maxLength: 100,
                    keyboardType: TextInputType.emailAddress,
                    style: TextStyle(color: p.textPrimary, fontSize: 15),
                    decoration:
                        box(tr.fbContactHint, CupertinoIcons.at),
                  ),
                  const SizedBox(height: 10),
                  // Screenshot (optional)
                  GestureDetector(
                    onTap: _pickPhoto,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.chip,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          if (_photo != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.memory(_photo!,
                                  width: 44, height: 44, fit: BoxFit.cover),
                            )
                          else
                            Icon(CupertinoIcons.photo,
                                color: p.textSecondary, size: 22),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _photo == null ? tr.fbAddPhoto : tr.fbPhotoAdded,
                              style: TextStyle(
                                  color: p.textPrimary,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (_photo != null)
                            IconButton(
                              onPressed: () => setState(() => _photo = null),
                              icon: Icon(CupertinoIcons.xmark_circle_fill,
                                  color: p.textSecondary),
                            ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    child: _error == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(_error!,
                                style:
                                    TextStyle(color: p.danger, fontSize: 13)),
                          ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr.fbPrivacy,
                    style: TextStyle(color: p.textHint, fontSize: 11),
                  ),
                ],
              ),
      ),
    );
  }
}

class _KindCard extends StatelessWidget {
  const _KindCard({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? p.primary : p.chip,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            AnimatedScale(
              scale: selected ? 1.2 : 1,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              child: Text(emoji, style: const TextStyle(fontSize: 22)),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? p.onPrimary : p.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Thank you!" with a green check that pops in.
class _Thanks extends StatelessWidget {
  const _Thanks({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Center(
        child: Column(
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, v, c) => Transform.scale(scale: v, child: c),
              child: Container(
                width: 84,
                height: 84,
                decoration: const BoxDecoration(
                  color: Color(0xFF34C759),
                  shape: BoxShape.circle,
                ),
                child: const Icon(CupertinoIcons.checkmark_alt,
                    color: Colors.white, size: 46),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              tr.fbThanks,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              tr.fbThanksBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textSecondary, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
