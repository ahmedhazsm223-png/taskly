import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/launcher/app_launcher.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';
import 'package:to_do_task/home/models/task_model.dart';

import 'app_snack_bar.dart';

/// Color and icon of each kind of action.
({Color color, IconData icon}) actionStyle(TaskActionKind k) => switch (k) {
      TaskActionKind.call => (
          color: const Color(0xFF34C759),
          icon: CupertinoIcons.phone_fill
        ),
      TaskActionKind.whatsapp => (
          color: const Color(0xFF25D366),
          icon: CupertinoIcons.chat_bubble_fill
        ),
      TaskActionKind.link => (
          color: const Color(0xFF0A84FF),
          icon: CupertinoIcons.link
        ),
      TaskActionKind.app => (
          color: const Color(0xFFAF52DE),
          icon: CupertinoIcons.square_grid_2x2_fill
        ),
    };

/// Runs the action; shows a message if the phone can't open it.
Future<void> runTaskAction(BuildContext context, TaskAction action) async {
  HapticFeedback.lightImpact();
  final tr = context.tr;
  final ok = await AppLauncher.instance.run(action);
  if (!ok && context.mounted) showAppSnackBar(context, tr.couldNotOpen);
}

/// The result of the picker: [action] null = removed.
typedef ActionChoice = ({TaskAction? action});

/// Sheet to choose the task's quick action. Returns null when closed.
Future<ActionChoice?> showActionPicker(
  BuildContext context, {
  TaskAction? current,
}) {
  return showAppSheet<ActionChoice>(
    context,
    builder: (_) => SheetSurface(child: _ActionPicker(current: current)),
  );
}

class _ActionPicker extends StatefulWidget {
  const _ActionPicker({this.current});

  final TaskAction? current;

  @override
  State<_ActionPicker> createState() => _ActionPickerState();
}

class _ActionPickerState extends State<_ActionPicker> {
  late TaskActionKind _kind = widget.current?.kind ?? TaskActionKind.call;
  late final _name = TextEditingController(
      text: widget.current?.kind == TaskActionKind.app
          ? ''
          : widget.current?.label ?? '');
  late final _value = TextEditingController(
      text: widget.current?.kind == TaskActionKind.app
          ? ''
          : widget.current?.value ?? '');
  final _search = TextEditingController();
  final _nameFocus = FocusNode();
  late String? _appPackage =
      widget.current?.kind == TaskActionKind.app ? widget.current!.value : null;
  String _appName = '';

  /// What was typed for each kind, so switching Call → WhatsApp → Link
  /// starts empty, and going back brings the old text back.
  final Map<TaskActionKind, (String, String)> _drafts = {};

  void _switchKind(TaskActionKind k) {
    if (k == _kind) return;
    _drafts[_kind] = (_value.text, _name.text);
    final (value, name) = _drafts[k] ?? ('', '');
    setState(() {
      _kind = k;
      _value.text = value;
      _name.text = name;
    });
  }

  @override
  void initState() {
    super.initState();
    _value.addListener(() => setState(() {}));
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _value.dispose();
    _search.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  bool get _canSave => _kind == TaskActionKind.app
      ? _appPackage != null
      : _value.text.trim().isNotEmpty;

  void _save() {
    final action = _kind == TaskActionKind.app
        ? TaskAction(
            kind: _kind,
            value: _appPackage!,
            label:
                _appName.isNotEmpty ? _appName : (widget.current?.label ?? ''),
          )
        : TaskAction(
            kind: _kind,
            value: _value.text.trim(),
            label: _name.text.trim(),
          );
    Navigator.pop<ActionChoice>(context, (action: action));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: tr.quickAction,
          icon: CupertinoIcons.bolt_fill,
          subtitle: tr.quickActionHint,
        ),
        const SizedBox(height: 18),
        // The 4 kinds.
        Row(
          children: [
            for (final k in TaskActionKind.values) ...[
              if (k != TaskActionKind.values.first) const SizedBox(width: 8),
              Expanded(
                child: _KindTile(
                  kind: k,
                  label: switch (k) {
                    TaskActionKind.call => tr.actionCall,
                    TaskActionKind.whatsapp => tr.actionWhatsApp,
                    TaskActionKind.link => tr.actionLink,
                    TaskActionKind.app => tr.actionApp,
                  },
                  selected: _kind == k,
                  onTap: () => _switchKind(k),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: KeyedSubtree(
              key: ValueKey(_kind),
              child: _kind == TaskActionKind.app
                  ? _appList(p, tr)
                  : _fields(p, tr),
            ),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _canSave ? _save : null,
          style: FilledButton.styleFrom(
            backgroundColor: p.primary,
            foregroundColor: p.onPrimary,
            disabledBackgroundColor: p.chip,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: const StadiumBorder(),
          ),
          child: Text(tr.save,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        ),
        if (widget.current != null)
          TextButton.icon(
            onPressed: () =>
                Navigator.pop<ActionChoice>(context, (action: null)),
            style: TextButton.styleFrom(
              foregroundColor: Colors.redAccent,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: const Icon(CupertinoIcons.trash, size: 17),
            label: Text(tr.removeAction,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }

  Widget _field(
    AppPalette p, {
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboard,
    FocusNode? focus,
    TextInputAction? action,
    VoidCallback? onNext,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      focusNode: focus,
      textInputAction: action,
      onSubmitted: onNext == null ? null : (_) => onNext(),
      // Keep the field (and the one under it) above the keyboard.
      scrollPadding: const EdgeInsets.only(bottom: 140),
      style: TextStyle(color: p.textPrimary, fontSize: 15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: p.textHint),
        prefixIcon: Icon(icon, size: 18, color: p.textSecondary),
        filled: true,
        fillColor: p.chip,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _fields(AppPalette p, AppStrings tr) {
    final isLink = _kind == TaskActionKind.link;
    return Column(
      children: [
        // Call / WhatsApp: choose someone from the phone's contacts.
        if (_kind == TaskActionKind.call ||
            _kind == TaskActionKind.whatsapp) ...[
          _PickContactButton(
            onPicked: (name, number) {
              HapticFeedback.mediumImpact();
              setState(() {
                _value.text = number;
                if (name.isNotEmpty) _name.text = name;
              });
            },
          ),
          const SizedBox(height: 10),
        ],
        _field(
          p,
          controller: _value,
          hint: isLink ? tr.linkAddress : tr.phoneNumber,
          icon: isLink ? CupertinoIcons.globe : CupertinoIcons.phone,
          keyboard: isLink ? TextInputType.url : TextInputType.phone,
          // "Next" on the keyboard goes straight to the name.
          action: TextInputAction.next,
          onNext: () => _nameFocus.requestFocus(),
        ),
        const SizedBox(height: 10),
        _field(
          p,
          controller: _name,
          hint: tr.contactName,
          icon: CupertinoIcons.person,
          focus: _nameFocus,
          action: TextInputAction.done,
          onNext: () => FocusManager.instance.primaryFocus?.unfocus(),
        ),
      ],
    );
  }

  Widget _appList(AppPalette p, AppStrings tr) {
    return Column(
      children: [
        _field(
          p,
          controller: _search,
          hint: tr.searchApps,
          icon: CupertinoIcons.search,
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 260,
          child: FutureBuilder<List<PhoneApp>>(
            future: AppLauncher.instance.apps(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CupertinoActivityIndicator());
              }
              final q = _search.text.trim().toLowerCase();
              final list = [
                for (final a in snap.data!)
                  if (q.isEmpty || a.name.toLowerCase().contains(q)) a,
              ];
              if (list.isEmpty) {
                return Center(
                  child:
                      Text(tr.noApps, style: TextStyle(color: p.textSecondary)),
                );
              }
              return GridView.builder(
                padding: EdgeInsets.zero,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.82,
                ),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final a = list[i];
                  final selected = a.package == _appPackage;
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _appPackage = a.package;
                        _appName = a.name;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: selected
                            ? actionStyle(TaskActionKind.app)
                                .color
                                .withValues(alpha: 0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? actionStyle(TaskActionKind.app).color
                              : Colors.transparent,
                          width: 1.6,
                        ),
                      ),
                      child: Column(
                        children: [
                          AnimatedScale(
                            scale: selected ? 1.08 : 1,
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOutBack,
                            child: _AppIcon(bytes: a.icon, size: 42),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            a.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: p.textPrimary,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _KindTile extends StatelessWidget {
  const _KindTile({
    required this.kind,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final TaskActionKind kind;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = actionStyle(kind);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? style.color.withValues(alpha: 0.16) : p.chip,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? style.color : Colors.transparent,
            width: 1.6,
          ),
        ),
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: selected ? style.color : p.surface,
                shape: BoxShape.circle,
              ),
              child: Icon(style.icon,
                  size: 17, color: selected ? Colors.white : style.color),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppIcon extends StatelessWidget {
  const _AppIcon({required this.bytes, required this.size});

  final Uint8List? bytes;
  final double size;

  @override
  Widget build(BuildContext context) {
    final b = bytes;
    if (b == null) {
      return Icon(CupertinoIcons.app,
          size: size, color: context.palette.textHint);
    }
    return Image.memory(b, width: size, height: size, gaplessPlayback: true);
  }
}

/// The action as a button: "📞 Call Dr. Ahmed", "Open WhatsApp" (with the
/// app's own icon)… Tap to run it. [onEdit] makes it open the picker instead.
class TaskActionButton extends StatelessWidget {
  const TaskActionButton({
    super.key,
    required this.action,
    this.onEdit,
    this.big = false,
  });

  final TaskAction action;
  final VoidCallback? onEdit;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final style = actionStyle(action.kind);
    final iconSize = big ? 22.0 : 16.0;

    Widget icon = Icon(style.icon, size: iconSize * 0.8, color: Colors.white);
    icon = Container(
      width: iconSize + 8,
      height: iconSize + 8,
      decoration: BoxDecoration(color: style.color, shape: BoxShape.circle),
      child: Center(child: icon),
    );
    if (action.kind == TaskActionKind.app) {
      icon = FutureBuilder<Uint8List?>(
        future: AppLauncher.instance.iconOf(action.value),
        builder: (_, snap) => snap.data == null
            ? icon
            : _AppIcon(bytes: snap.data, size: iconSize + 8),
      );
    }

    return Material(
      color: style.color.withValues(alpha: big ? 0.22 : 0.14),
      shape: StadiumBorder(
        side: BorderSide(color: style.color.withValues(alpha: 0.45)),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onEdit ?? () => runTaskAction(context, action),
        child: Padding(
          padding: EdgeInsets.fromLTRB(5, 5, big ? 18 : 12, 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              SizedBox(width: big ? 10 : 7),
              Flexible(
                child: Text(
                  tr.actionTitle(action.kind, action.label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: big ? 16 : 12.5,
                    fontWeight: FontWeight.w700,
                    color: big ? Colors.white : p.textPrimary,
                  ),
                ),
              ),
              if (onEdit != null) ...[
                const SizedBox(width: 6),
                Icon(CupertinoIcons.pencil, size: 14, color: p.textSecondary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Small round button on a checklist step: its action's icon (or the app's
/// icon), or an empty ⚡ when it has none. [onTap] edits or runs it.
class StepActionIcon extends StatelessWidget {
  const StepActionIcon({super.key, required this.action, required this.onTap});

  final TaskAction? action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = action;
    Widget child;
    if (a == null) {
      child = Icon(CupertinoIcons.bolt, size: 15, color: p.textHint);
    } else {
      final style = actionStyle(a.kind);
      final dot = Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(color: style.color, shape: BoxShape.circle),
        child: Icon(style.icon, size: 12, color: Colors.white),
      );
      child = a.kind != TaskActionKind.app
          ? dot
          : FutureBuilder<Uint8List?>(
              future: AppLauncher.instance.iconOf(a.value),
              builder: (_, snap) => snap.data == null
                  ? dot
                  : _AppIcon(bytes: snap.data, size: 24),
            );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (c, an) => ScaleTransition(scale: an, child: c),
          child: KeyedSubtree(key: ValueKey(a), child: child),
        ),
      ),
    );
  }
}

/// "Choose from contacts": opens the phone's contacts app.
class _PickContactButton extends StatelessWidget {
  const _PickContactButton({required this.onPicked});

  final void Function(String name, String number) onPicked;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = actionStyle(TaskActionKind.call).color;
    return Material(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          FocusManager.instance.primaryFocus?.unfocus();
          final c = await AppLauncher.instance.pickContact();
          if (c != null) onPicked(c.name, c.number);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(CupertinoIcons.person_crop_circle_fill_badge_plus,
                  color: color, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  context.tr.pickFromContacts,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              Icon(CupertinoIcons.chevron_forward, size: 16, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
