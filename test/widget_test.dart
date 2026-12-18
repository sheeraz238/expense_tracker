import 'package:expense_tracker/core/theme/app_text_styles.dart';
import 'package:expense_tracker/core/theme/app_theme.dart';
import 'package:expense_tracker/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('AppShell renders 3 tabs and switches screens', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: PocketLedgerApp()));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Analytics'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Default tab is Home with Local Preview badge and empty state.
    expect(find.text('Local Preview'), findsOneWidget);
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

  testWidgets('QuickAddSheet validates input and supports add/edit/delete', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: PocketLedgerApp()));
    await tester.pumpAndSettle();

    // Open Quick Add sheet.
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Quick Add'), findsOneWidget);

    // Saving empty form displays validation error.
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount.'), findsOneWidget);

    // Enter smart text and verify live preview chips.
    await tester.enterText(
      find.byType(TextField).first,
      'uber 12.50 usd transport',
    );
    await tester.pumpAndSettle();
    expect(find.text(r'$12.50'), findsOneWidget);

    // Save expense and verify it appears on HomeScreen.
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();
    expect(find.text('Uber'), findsOneWidget);
    expect(find.text(r'$12.50'), findsOneWidget);
    expect(find.text('No expenses yet'), findsNothing);

    // Tap expense to edit its title.
    await tester.tap(find.text('Uber'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Expense'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Uber'), 'Uber Ride');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Uber Ride'), findsOneWidget);

    // Soft-delete via tile delete button returns to empty state.
    await tester.tap(find.byTooltip('Delete expense'));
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
