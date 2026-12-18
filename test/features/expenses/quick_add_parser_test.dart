import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:expense_tracker/features/expenses/domain/quick_add_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = QuickAddParser();

  group('QuickAddParser', () {
    test('parses basic whole-number entry with category keyword', () {
      final result = parser.parse(
        'chai 250 food',
        baseCurrency: CurrencyCode.PKR,
      );

      expect(result.isValid, isTrue);
      expect(result.title, 'Chai');
      expect(result.amountMinor, 25000);
      expect(result.currency, CurrencyCode.PKR);
      expect(result.hasExplicitCurrency, isFalse);
      expect(result.category, ExpenseCategory.food);
      expect(result.hasExplicitCategory, isTrue);
    });

    test('parses decimal amount with explicit USD currency and category', () {
      final result = parser.parse(
        'uber 12.50 usd transport',
        baseCurrency: CurrencyCode.PKR,
      );

      expect(result.isValid, isTrue);
      expect(result.title, 'Uber');
      expect(result.amountMinor, 1250);
      expect(result.currency, CurrencyCode.USD);
      expect(result.hasExplicitCurrency, isTrue);
      expect(result.category, ExpenseCategory.transport);
      expect(result.errorMessage, isNull);
    });

    test('parses single-decimal amount without floating-point drift', () {
      final result = parser.parse('coffee 4.5', baseCurrency: CurrencyCode.USD);

      expect(result.isValid, isTrue);
      expect(result.amountMinor, 450);
      expect(result.currency, CurrencyCode.USD);
      expect(result.category, ExpenseCategory.food);
      expect(result.title, 'Coffee');
    });

    test('defaults to base currency when currency is omitted', () {
      final result = parser.parse(
        'lunch 18.75',
        baseCurrency: CurrencyCode.EUR,
      );

      expect(result.isValid, isTrue);
      expect(result.currency, CurrencyCode.EUR);
      expect(result.hasExplicitCurrency, isFalse);
      expect(result.amountMinor, 1875);
      expect(result.category, ExpenseCategory.food);
    });

    test('falls back to other when category keyword is unknown', () {
      final result = parser.parse(
        'guitar picks 300',
        baseCurrency: CurrencyCode.USD,
      );

      expect(result.isValid, isTrue);
      expect(result.title, 'Guitar picks');
      expect(result.amountMinor, 30000);
      expect(result.category, ExpenseCategory.other);
      expect(result.hasExplicitCategory, isFalse);
    });

    test('recognizes PKR, USD, EUR, and GBP keywords and symbols', () {
      final pkr = parser.parse(
        'biryani 450 pkr',
        baseCurrency: CurrencyCode.USD,
      );
      expect(pkr.currency, CurrencyCode.PKR);
      expect(pkr.amountMinor, 45000);
      expect(pkr.category, ExpenseCategory.food);

      final rs = parser.parse('rs. 1,250.75 petrol');
      expect(rs.currency, CurrencyCode.PKR);
      expect(rs.amountMinor, 125075);
      expect(rs.category, ExpenseCategory.transport);

      final usdSymbol = parser.parse(r'$19.99 netflix');
      expect(usdSymbol.currency, CurrencyCode.USD);
      expect(usdSymbol.amountMinor, 1999);
      expect(usdSymbol.category, ExpenseCategory.bills);

      final eurSuffix = parser.parse('25eur groceries');
      expect(eurSuffix.currency, CurrencyCode.EUR);
      expect(eurSuffix.amountMinor, 2500);
      expect(eurSuffix.category, ExpenseCategory.food);

      final gbp = parser.parse('pharmacy 9.20 gbp');
      expect(gbp.currency, CurrencyCode.GBP);
      expect(gbp.amountMinor, 920);
      expect(gbp.category, ExpenseCategory.health);
    });

    test('handles empty, whitespace, and amountless text without throwing', () {
      final empty = parser.parse('');
      expect(empty.isValid, isFalse);
      expect(empty.amountMinor, isNull);
      expect(empty.errorMessage, isNotNull);

      final spaces = parser.parse('   ');
      expect(spaces.isValid, isFalse);
      expect(spaces.amountMinor, isNull);

      final noAmount = parser.parse('just coffee please');
      expect(noAmount.isValid, isFalse);
      expect(noAmount.amountMinor, isNull);
      expect(noAmount.errorMessage, isNotNull);
    });

    test('rejects negative and zero amounts', () {
      expect(parser.parse('-50 chai').isValid, isFalse);
      expect(parser.parse('uber -12.50 usd').isValid, isFalse);
      expect(parser.parse('0 chai').isValid, isFalse);
      expect(parser.parse('0.00 coffee').isValid, isFalse);
      expect(parser.parse('−15 lunch').isValid, isFalse);
    });

    test('rejects huge, scientific, malformed, and >2-decimal amounts', () {
      expect(parser.parse('chai 1000000000').isValid, isFalse);
      expect(parser.parse('chai 999999999999').isValid, isFalse);
      expect(parser.parse('chai 1e12').isValid, isFalse);
      expect(parser.parse('coffee 12.345').isValid, isFalse);
      expect(parser.parse('item 12.34.56').isValid, isFalse);
    });
  });
}
