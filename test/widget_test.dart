import 'package:expense_tracker/core/theme/app_text_styles.dart';
import 'package:expense_tracker/core/theme/app_theme.dart';
import 'package:expense_tracker/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('AppShell renders 3 tabs and switches placeholder screens', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PocketLedgerApp());

    // NavigationBar has all 3 destinations.
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Analytics'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Default tab is Home.
    expect(find.text('Safe to spend today'), findsOneWidget);
    expect(find.text('No expenses yet'), findsOneWidget);

    // Switch to Analytics tab.
    await tester.tap(find.text('Analytics'));
    await tester.pumpAndSettle();
    expect(find.text('No insights yet'), findsOneWidget);

    // Switch to Settings tab.
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Preferences coming soon'), findsOneWidget);

    // Switch back to Home tab.
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('No expenses yet'), findsOneWidget);
  });

  test('Themes use expected calm neutral base surfaces', () {
    expect(AppTheme.light.brightness, Brightness.light);
    expect(AppTheme.light.scaffoldBackgroundColor, const Color(0xFFF8FAFC));
    expect(AppTheme.light.colorScheme.surface, const Color(0xFFF8FAFC));

    expect(AppTheme.dark.brightness, Brightness.dark);
    expect(AppTheme.dark.scaffoldBackgroundColor, const Color(0xFF0F172A));
    expect(AppTheme.dark.colorScheme.surface, const Color(0xFF0F172A));
  });

  test('AppTextStyles.tabular enables tabularFigures once', () {
    final styled = AppTextStyles.tabular(const TextStyle(fontSize: 16));
    expect(styled.fontFeatures, contains(const FontFeature.tabularFigures()));

    final doubleStyled = AppTextStyles.tabular(styled);
    expect(
      doubleStyled.fontFeatures
          ?.where((feature) => feature == const FontFeature.tabularFigures())
          .length,
      1,
    );
  });
}
