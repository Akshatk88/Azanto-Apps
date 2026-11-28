import 'package:flutter/material.dart';

/// Theme-aware colours for taxi screens (light + dark).
extension TxColors on BuildContext {
  bool get txDark => Theme.of(this).brightness == Brightness.dark;
  Color get txBg => txDark ? const Color(0xFF0D1B2A) : const Color(0xFFF8FAFC);
  Color get txCard => txDark ? const Color(0xFF112233) : const Color(0xFFFFFFFF);
  Color get txBorder => txDark ? const Color(0xFF1E2D3D) : const Color(0xFFE2E8F0);
  Color get txText => txDark ? Colors.white : const Color(0xFF0F172A);
  Color get txMuted => txDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  Color get txSoft => txDark ? Colors.white70 : const Color(0xFF475569);
  Color get txShadow => txDark ? Colors.black38 : const Color(0x14000000);
}
