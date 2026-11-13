import 'package:flutter/painting.dart';

/// Corner radii (design/component_inventory.md §2e).
abstract final class AppRadii {
  static const double sm = 4; // Checkbox
  static const double md = 8; // Segment thumb, time slot, small tags
  static const double lg = 12; // ALL cards, inputs, buttons, banners, image frames
  static const double sheet = 24; // Top corners of sheets; dialogs
  static const double full = 9999; // Chips, avatar, pill toggle

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius sheetAll = BorderRadius.all(Radius.circular(sheet));
  static const BorderRadius sheetTop = BorderRadius.vertical(top: Radius.circular(sheet));
  static const BorderRadius fullAll = BorderRadius.all(Radius.circular(full));
}
