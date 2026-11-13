/// Spacing tokens in logical pixels (design/component_inventory.md §2d).
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double smd = 12;
  static const double md = 16; // Card padding, gap between cards
  static const double lg = 24;
  static const double xl = 32;

  static const double pageMargin = 20; // Horizontal screen margin
  static const double gutter = 16;
  static const double maxContentWidth = 560; // Tablet
  static const double minTouchTarget = 48;

  /// Horizontal padding inside buttons (AppButton and themed Material buttons).
  static const double buttonPaddingH = 20;

  /// Large inner padding of AppCard (AppCardPadding.lg).
  static const double cardPaddingLg = 20;
}
