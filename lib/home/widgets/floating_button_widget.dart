import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/theme/app_colors.dart';

/// Pill input with a round "Add" button.
class FloatingButtonWidget extends StatelessWidget {
  const FloatingButtonWidget({
    super.key,
    required this.controller,
    required this.onPressed,
    required this.onDetails,
  });

  final TextEditingController controller;
  final void Function()? onPressed;

  /// Opens the full editor (category, due date, reminder).
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 6, 6, 6),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(28),
          boxShadow: p.shadow,
        ),
        child: Row(
          // Keep the buttons at the bottom while the text grows upward.
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                // Grows from 1 to 5 lines, then scrolls inside.
                minLines: 1,
                maxLines: 5,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => onPressed?.call(),
                style: TextStyle(color: p.textPrimary, fontSize: 15),
                decoration: InputDecoration(
                  hintText: tr.inputHint,
                  hintStyle: TextStyle(color: p.textHint),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            IconButton(
              onPressed: onDetails,
              icon: Icon(
                CupertinoIcons.calendar_badge_plus,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(width: 2),
            Material(
              color: p.primary,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onPressed,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.add, color: p.onPrimary, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        tr.add,
                        style: TextStyle(
                          color: p.onPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
