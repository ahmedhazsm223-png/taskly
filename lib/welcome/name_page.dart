import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';

/// Asked once, on the first launch: "What should we call you?".
class NamePage extends StatefulWidget {
  const NamePage({super.key, required this.onSaved});

  final ValueChanged<String> onSaved;

  @override
  State<NamePage> createState() => _NamePageState();
}

class _NamePageState extends State<NamePage>
    with SingleTickerProviderStateMixin {
  final _name = TextEditingController();
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _in.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    HapticFeedback.mediumImpact();
    FocusScope.of(context).unfocus();
    widget.onSaved(name);
  }

  /// Fades + slides one part in; [i] makes later parts start later.
  Widget _rise(int i, Widget child) {
    final a = CurvedAnimation(
      parent: _in,
      curve: Interval(i * 0.12, 0.6 + i * 0.12, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position:
            Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(a),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final ready = _name.text.trim().isNotEmpty;
    // A preview of the greeting the user will see on the home screen.
    final preview = ready ? tr.greeting(_name.text.trim()) : ' ';

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _rise(
                    0,
                    Text(
                      tr.welcomeHi,
                      style: TextStyle(fontSize: 18, color: p.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _rise(
                    1,
                    Text(
                      tr.askName,
                      style: TextStyle(
                        fontSize: 32,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  _rise(
                    2,
                    TextField(
                      controller: _name,
                      autofocus: true,
                      maxLength: 24,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _save(),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: tr.nameHint,
                        hintStyle: TextStyle(color: p.textHint),
                        counterText: '',
                        filled: true,
                        fillColor: p.surface,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 20),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Live preview of the greeting.
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Text(
                      preview,
                      key: ValueKey(preview),
                      style: TextStyle(fontSize: 14, color: p.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 26),
                  _rise(
                    3,
                    AnimatedScale(
                      scale: ready ? 1 : 0.96,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutBack,
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: ready ? _save : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: p.primary,
                            foregroundColor: p.onPrimary,
                            disabledBackgroundColor: p.chip,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: const StadiumBorder(),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                tr.letsGo,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_forward_rounded, size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
