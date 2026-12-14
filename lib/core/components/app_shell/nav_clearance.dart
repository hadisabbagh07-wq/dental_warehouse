import 'dart:math' as math;

import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Space a scrolling page inside the app shell leaves at its end, so its
/// last card scrolls fully above the floating bottom nav.
///
/// The shell's `Scaffold(extendBody: true)` reports the nav's real height
/// (system gesture bar included) as the bottom padding; a small gap is
/// added on top. Never less than [KSpacing.bottomNavClearance].
extension NavClearance on BuildContext {
  double get navClearance => math.max(
    KSpacing.bottomNavClearance,
    MediaQuery.paddingOf(this).bottom + KSpacing.s16,
  );
}
