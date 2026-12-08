import 'package:material_ui/material_ui.dart';

/// Soft shadows for light mode. Dark mode uses borders instead (see
/// `AppElevation.dark`), because shadows are invisible on dark surfaces.
abstract final class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x0A111827), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0F111827), blurRadius: 12, offset: Offset(0, 4)),
  ];
  static const sheet = [
    BoxShadow(color: Color(0x1F111827), blurRadius: 24, offset: Offset(0, -4)),
  ];
  static const nav = [
    BoxShadow(color: Color(0x33111827), blurRadius: 20, offset: Offset(0, 8)),
  ];
  static const hero = [
    BoxShadow(color: Color(0x402563EB), blurRadius: 20, offset: Offset(0, 8)),
  ];
}
