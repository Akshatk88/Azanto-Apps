import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/presentation/branding/theme_provider.dart' as food_theme;

/// Taxi appearance is the same setting as Food's: this notifier only mirrors
/// Food's [food_theme.themeProvider], so choosing Light / Dark / System on
/// either side changes both sides at once.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(food_theme.themeProvider);

  void setThemeMode(ThemeMode mode) {
    ref.read(food_theme.themeProvider.notifier).setTheme(switch (mode) {
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
      ThemeMode.system => 'System',
    });
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);
