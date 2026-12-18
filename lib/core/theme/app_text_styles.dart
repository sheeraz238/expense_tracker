import 'package:material_ui/material_ui.dart';

/// Shared typography helpers for PocketLedger.
abstract final class AppTextStyles {
  static const List<FontFeature> _tabularFeatures = [
    FontFeature.tabularFigures(),
  ];

  /// Returns [base] with [FontFeature.tabularFigures] enabled so digits align
  /// vertically across currency lists, totals, and cards.
  static TextStyle tabular(TextStyle base) {
    final existing = base.fontFeatures ?? const <FontFeature>[];
    final hasTabular = existing.contains(const FontFeature.tabularFigures());
    return base.copyWith(
      fontFeatures: hasTabular ? existing : [...existing, ..._tabularFeatures],
    );
  }

  /// Prominent numeric style for currency amounts with tabular figures.
  static TextStyle currencyAmount(TextTheme textTheme, {TextStyle? base}) {
    final style = base ?? textTheme.headlineMedium ?? const TextStyle();
    return tabular(style.copyWith(fontWeight: FontWeight.w700));
  }
}
