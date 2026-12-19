import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/core/settings/settings_cubit.dart';
import 'package:to_do_task/core/theme/app_colors.dart';
import 'package:to_do_task/core/widgets/app_sheet.dart';

/// Settings → Tools → Text size: four sizes, the whole app changes live.
Future<void> showTextSizeSheet(BuildContext context) {
  AppFirebase.instance.screen('text_size');
  // SettingsCubit is above the whole app, so the sheet finds it itself.
  return showAppSheet<void>(context, builder: (_) => const _TextSizeSheet());
}

const textSizes = <double>[0.9, 1.0, 1.15, 1.3];

class _TextSizeSheet extends StatelessWidget {
  const _TextSizeSheet();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tr = context.tr;
    final names = [tr.textSmall, tr.textDefault, tr.textLarge, tr.textHuge];
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, s) {
        final cubit = context.read<SettingsCubit>();
        var index = textSizes.indexWhere((v) => (v - s.textScale).abs() < 0.01);
        if (index < 0) index = 1;
        return SheetSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SheetHeader(
                title: tr.textSizeTitle,
                icon: CupertinoIcons.textformat_size,
                subtitle: tr.textSizeSubtitle,
              ),
              const SizedBox(height: 18),
              // Live preview: a small task card.
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: p.chip,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: p.textHint, width: 1.6),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr.textPreviewTitle,
                              style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          Text(tr.textPreviewBody,
                              style: TextStyle(
                                  color: p.textSecondary, fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              // Four "Aa" buttons, each a bit bigger.
              Row(
                children: [
                  for (var i = 0; i < textSizes.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: i == index,
                        label: names[i],
                        excludeSemantics: true,
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            cubit.setTextScale(textSizes[i]);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            height: 84,
                            decoration: BoxDecoration(
                              color: i == index ? p.primary : p.chip,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Aa',
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                    color: i == index
                                        ? p.onPrimary
                                        : p.textPrimary,
                                    fontSize: 16 + i * 5.0,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  names[i],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                    color: i == index
                                        ? p.onPrimary
                                        : p.textSecondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Text(tr.textSizeNote,
                  style: TextStyle(color: p.textHint, fontSize: 12)),
            ],
          ),
        );
      },
    );
  }
}
