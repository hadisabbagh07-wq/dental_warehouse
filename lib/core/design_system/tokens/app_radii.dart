import 'package:material_ui/material_ui.dart';

/// Corner radii. CLAUDE.md section 6.
abstract final class AppRadii {
  static const double thumb = 12;
  static const double card = 16;
  static const double hero = 22;
  static const double pill = 999;

  static const thumbAll = BorderRadius.all(Radius.circular(thumb));
  static const cardAll = BorderRadius.all(Radius.circular(card));
  static const heroAll = BorderRadius.all(Radius.circular(hero));
  static const pillAll = BorderRadius.all(Radius.circular(pill));
  static const sheetTop = BorderRadiusDirectional.vertical(
    top: Radius.circular(hero),
  );
}
