import 'package:expense_tracker/features/currency/domain/currency_converter.dart';
import 'package:expense_tracker/features/currency/domain/exchange_rates_snapshot.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final snapshot = ExchangeRatesSnapshot(
    baseCurrency: CurrencyCode.USD,
    rates: const {
      CurrencyCode.USD: 1.0,
      CurrencyCode.EUR: 0.92,
      CurrencyCode.GBP: 0.79,
      CurrencyCode.PKR: 278.5,
    },
    lastFetchedAt: DateTime.utc(2026, 12, 19),
    isFromCache: false,
  );

  group('CurrencyConverter', () {
    test('returns exact integer identity for same currency without rates', () {
      final result = CurrencyConverter.convertMinor(
        amountMinor: 12345,
        from: CurrencyCode.PKR,
        to: CurrencyCode.PKR,
        rates: null,
      );

      expect(result, 12345);
    });

    test(
      'converts cross-currency amounts and rounds to nearest minor unit',
      () {
        // $10.00 -> PKR at 278.5 = 2785.00 PKR (278500 paisa)
        final usdToPkr = CurrencyConverter.convertMinor(
          amountMinor: 1000,
          from: CurrencyCode.USD,
          to: CurrencyCode.PKR,
          rates: snapshot,
        );
        expect(usdToPkr, 278500);

        // 1000 paisa (10.00 PKR) -> USD at 278.5 = 3.5906... cents -> 4 cents
        final pkrToUsd = CurrencyConverter.convertMinor(
          amountMinor: 1000,
          from: CurrencyCode.PKR,
          to: CurrencyCode.USD,
          rates: snapshot,
        );
        expect(pkrToUsd, 4);

        // 10000 EUR minor (100.00 EUR) -> GBP: 10000 * (0.79 / 0.92) = 8586.956... -> 8587
        final eurToGbp = CurrencyConverter.convertMinor(
          amountMinor: 10000,
          from: CurrencyCode.EUR,
          to: CurrencyCode.GBP,
          rates: snapshot,
        );
        expect(eurToGbp, 8587);
      },
    );

    test('returns null when snapshot or target rate is missing', () {
      expect(
        CurrencyConverter.convertMinor(
          amountMinor: 1000,
          from: CurrencyCode.USD,
          to: CurrencyCode.PKR,
          rates: null,
        ),
        isNull,
      );

      final partialRates = ExchangeRatesSnapshot(
        baseCurrency: CurrencyCode.USD,
        rates: const {CurrencyCode.USD: 1.0, CurrencyCode.EUR: 0.92},
        lastFetchedAt: DateTime.utc(2026, 12, 19),
        isFromCache: true,
      );
      expect(
        CurrencyConverter.convertMinor(
          amountMinor: 1000,
          from: CurrencyCode.USD,
          to: CurrencyCode.PKR,
          rates: partialRates,
        ),
        isNull,
      );
    });
  });
}
