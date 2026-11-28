import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// The app's text scale: the system font size, capped the way the host app caps
/// it, times the same screen factor `.sp` applies.
///
/// Text under this scaler uses plain `fontSize` values and comes out the same
/// size as `fontSize.sp` under the host's scaler. The taxi section installs it
/// for all of its text, so never combine it with `.sp` (that scales twice).
TextScaler appTextScaler() {
  final system = WidgetsBinding.instance.platformDispatcher.textScaleFactor
      .clamp(0.85, 1.2);
  return TextScaler.linear(system * ScreenUtil().scaleText);
}
