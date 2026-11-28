import 'package:flutter/material.dart';

extension MediaQueryX on BuildContext {
  Size get screenSize => MediaQuery.sizeOf(this);
  double get screenWidth => MediaQuery.sizeOf(this).width;
  double get screenHeight => MediaQuery.sizeOf(this).height;
  EdgeInsets get viewPadding => MediaQuery.viewPaddingOf(this);
  /// Fixed-height boxes holding text: grows with system font scale (1.0 normally, capped).
  double scaledH(double h) =>
      h * MediaQuery.textScalerOf(this).scale(1.0).clamp(1.0, 1.6);

  /// Grid childAspectRatio that gets taller as the font scale grows.
  double scaledRatio(double r) =>
      r / MediaQuery.textScalerOf(this).scale(1.0).clamp(1.0, 1.6);

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// Column count for product grids — keeps tablets from stretching cards.
  int get productGridColumns {
    final w = screenWidth;
    if (w >= 900) return 5;
    if (w >= 640) return 4;
    if (w >= 380) return 3;
    return 2;
  }
}
