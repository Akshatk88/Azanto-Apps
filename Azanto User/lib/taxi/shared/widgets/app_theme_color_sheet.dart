import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/presentation/branding/theme_color_provider.dart';
import '../../core/theme/tx_colors.dart';

/// "App Theme" picker: the same brand-colour choice as Food's Profile >
/// App Theme. It is one shared palette, so picking here repaints Food too.
void showAppThemeColorSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => const _AppThemeColorSheet(),
  );
}

class _AppThemeColorSheet extends ConsumerWidget {
  const _AppThemeColorSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(themeColorProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: context.txCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'App Theme 🎨',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: context.txText,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pick your favorite brand color',
              style: TextStyle(fontSize: 13, color: context.txMuted),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 20,
              runSpacing: 20,
              children: AppThemeColor.values.map((option) {
                final isSelected = option == selected;
                return GestureDetector(
                  onTap: () {
                    ref.read(themeColorProvider.notifier).setColor(option);
                    Navigator.pop(context);
                  },
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: option.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? (isDark ? Colors.white : Colors.black87)
                                : Colors.transparent,
                            width: 2.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: option.color.withValues(alpha: 0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: isSelected
                            ? const Icon(Icons.check_rounded,
                                color: Colors.white, size: 24)
                            : null,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        option.label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                          color: context.txText,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
