import 'package:material_ui/material_ui.dart';

/// WCAG 2.x contrast ratio between two opaque colours.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// WCAG AA: 4.5 for normal text, 3.0 for large text (>= 18.66 px bold or
/// >= 24 px regular) and for icons and other non-text UI.
const aaNormal = 4.5;
const aaLarge = 3.0;
