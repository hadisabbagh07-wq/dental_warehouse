import 'package:material_ui/material_ui.dart';

/// Raw colour values. The ONLY file in the app that holds hex colours.
///
/// Light values come from CLAUDE.md section 6. Values marked "added" were
/// introduced in Phase 1 to meet WCAG AA (see PR notes); dark values are
/// derived from the same semantic roles.
abstract final class KColors {
  // Light: CLAUDE.md section 6.
  /// The blue of the Sahli mark and the app icon.
  static const brand = Color(0xFF1D4ED8);
  static const primary = Color(0xFF3B82F6);
  static const primaryStrong = Color(0xFF2563EB);
  static const ink = Color(0xFF111827);
  static const muted = Color(0xFF6B7280);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFF5F7FA);
  static const border = Color(0xFFEEF1F5);
  static const success = Color(0xFF15803D);
  static const warning = Color(0xFFC2610C);
  static const danger = Color(0xFFD63B57);
  static const successTint = Color(0xFFDFF6EA);
  static const warningTint = Color(0xFFFFEBD6);
  static const dangerTint = Color(0xFFFFE4E8);
  static const violet = Color(0xFF7C3AED);
  static const pink = Color(0xFFD63B57);
  static const mint = Color(0xFF15803D);
  static const sky = Color(0xFF2563EB);
  static const peach = Color(0xFFC2610C);

  // Light: added for AA on small text.
  static const onSuccessTint = Color(0xFF166534);
  static const onWarningTint = Color(0xFF9A3412);
  static const onDangerTint = Color(0xFFBE123C);
  static const heroEnd = Color(0xFF1D4ED8);
  static const primaryTint = Color(0xFFEFF6FF);
  static const violetTint = Color(0xFFEDE9FE);
  static const skyTint = Color(0xFFDBEAFE);
  static const white = Color(0xFFFFFFFF);
  static const scrim = Color(0x66111827);

  // Dark: derived from the same roles.
  static const darkBackground = Color(0xFF0B1120);
  static const darkSurface = Color(0xFF111827);
  static const darkSurfaceAlt = Color(0xFF1F2937);
  static const darkBorder = Color(0xFF273244);
  static const darkInk = Color(0xFFF3F4F6);
  static const darkMuted = Color(0xFF9CA3AF);
  static const darkPrimaryStrong = Color(0xFF60A5FA);
  static const darkPrimaryTint = Color(0xFF172554);
  static const darkNav = Color(0xFF030712);
  static const darkSuccess = Color(0xFF4ADE80);
  static const darkWarning = Color(0xFFFB923C);
  static const darkDanger = Color(0xFFF87171);
  static const darkSuccessTint = Color(0xFF0F2A1C);
  static const darkWarningTint = Color(0xFF2E1A0B);
  static const darkDangerTint = Color(0xFF2F1218);
  static const darkViolet = Color(0xFFA78BFA);
  static const darkPink = Color(0xFFFB7185);
  static const darkVioletTint = Color(0xFF2A1F47);
  static const darkPinkTint = Color(0xFF3A1620);
  static const darkScrim = Color(0x99000000);
}
