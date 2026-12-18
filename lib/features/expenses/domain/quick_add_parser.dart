import 'expense_enums.dart';

/// Immutable result produced by [QuickAddParser.parse].
///
/// Pure Dart only.
class QuickAddParseResult {
  const QuickAddParseResult({
    required this.rawInput,
    required this.title,
    required this.amountMinor,
    required this.currency,
    required this.category,
    required this.hasExplicitCurrency,
    required this.hasExplicitCategory,
    this.errorMessage,
  });

  final String rawInput;
  final String title;
  final int? amountMinor;
  final CurrencyCode currency;
  final ExpenseCategory category;
  final bool hasExplicitCurrency;
  final bool hasExplicitCategory;
  final String? errorMessage;

  bool get isValid =>
      amountMinor != null &&
      amountMinor! > 0 &&
      errorMessage == null &&
      title.trim().isNotEmpty;
}

/// Offline rule-based parser for single-line quick expense entries.
///
/// Examples:
/// - `"chai 250 food"` -> title: `"Chai"`, amountMinor: `25000`, category: `food`
/// - `"uber 12.50 usd transport"` -> title: `"Uber"`, amountMinor: `1250`,
///   currency: `USD`, category: `transport`
///
/// Never throws on empty, malformed, negative, or oversized input.
/// Uses strictly integer arithmetic for `amountMinor`.
class QuickAddParser {
  const QuickAddParser();

  /// Maximum supported amount in minor units (`999,999,999.99`).
  static const int maxAmountMinor = 99999999999;

  /// Maximum supported whole-number digits (9 digits = `999,999,999`).
  static const int _maxWholeDigits = 9;

  static final RegExp _whitespace = RegExp(r'\s+');
  static final RegExp _scientificNotation = RegExp(
    r'^[+-]?\d+(?:\.\d+)?[eE][+-]?\d+$',
  );
  static final RegExp _signedNumber = RegExp(r'^[+\-−]\d');
  static final RegExp _validUnsignedAmount = RegExp(
    r'^(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d+)?$',
  );
  static final RegExp _numericLike = RegExp(r'^[+\-−]?[\d.,]+$');
  static final RegExp _currencySymbolPrefix = RegExp(
    r'^(\$|€|£|rs\.?|pkr|usd|eur|gbp)([+\-−]?\d[\d.,]*)$',
    caseSensitive: false,
  );
  static final RegExp _currencySymbolSuffix = RegExp(
    r'^([+\-−]?\d[\d.,]*)(\$|€|£|pkr|usd|eur|gbp)$',
    caseSensitive: false,
  );

  static const Map<String, CurrencyCode> _currencyKeywords = {
    'usd': CurrencyCode.USD,
    r'$': CurrencyCode.USD,
    'dollar': CurrencyCode.USD,
    'dollars': CurrencyCode.USD,
    'eur': CurrencyCode.EUR,
    '€': CurrencyCode.EUR,
    'euro': CurrencyCode.EUR,
    'euros': CurrencyCode.EUR,
    'gbp': CurrencyCode.GBP,
    '£': CurrencyCode.GBP,
    'pound': CurrencyCode.GBP,
    'pounds': CurrencyCode.GBP,
    'pkr': CurrencyCode.PKR,
    'rs': CurrencyCode.PKR,
    'rs.': CurrencyCode.PKR,
    'rupee': CurrencyCode.PKR,
    'rupees': CurrencyCode.PKR,
  };

  static const Set<String> _genericCategoryTokens = {
    'food',
    'transport',
    'bills',
    'bill',
    'shopping',
    'health',
    'other',
  };

  static const Map<String, ExpenseCategory> _categoryKeywords = {
    // Food
    'food': ExpenseCategory.food,
    'chai': ExpenseCategory.food,
    'tea': ExpenseCategory.food,
    'coffee': ExpenseCategory.food,
    'lunch': ExpenseCategory.food,
    'dinner': ExpenseCategory.food,
    'breakfast': ExpenseCategory.food,
    'snack': ExpenseCategory.food,
    'snacks': ExpenseCategory.food,
    'meal': ExpenseCategory.food,
    'pizza': ExpenseCategory.food,
    'burger': ExpenseCategory.food,
    'biryani': ExpenseCategory.food,
    'grocery': ExpenseCategory.food,
    'groceries': ExpenseCategory.food,
    'restaurant': ExpenseCategory.food,
    'cafe': ExpenseCategory.food,
    'foodpanda': ExpenseCategory.food,
    'drink': ExpenseCategory.food,
    'drinks': ExpenseCategory.food,
    'milk': ExpenseCategory.food,
    'bread': ExpenseCategory.food,

    // Transport
    'transport': ExpenseCategory.transport,
    'uber': ExpenseCategory.transport,
    'careem': ExpenseCategory.transport,
    'indrive': ExpenseCategory.transport,
    'taxi': ExpenseCategory.transport,
    'cab': ExpenseCategory.transport,
    'bus': ExpenseCategory.transport,
    'train': ExpenseCategory.transport,
    'metro': ExpenseCategory.transport,
    'fuel': ExpenseCategory.transport,
    'petrol': ExpenseCategory.transport,
    'diesel': ExpenseCategory.transport,
    'gas': ExpenseCategory.transport,
    'parking': ExpenseCategory.transport,
    'toll': ExpenseCategory.transport,
    'ride': ExpenseCategory.transport,
    'flight': ExpenseCategory.transport,
    'bike': ExpenseCategory.transport,
    'rickshaw': ExpenseCategory.transport,

    // Bills
    'bills': ExpenseCategory.bills,
    'bill': ExpenseCategory.bills,
    'rent': ExpenseCategory.bills,
    'electricity': ExpenseCategory.bills,
    'electric': ExpenseCategory.bills,
    'water': ExpenseCategory.bills,
    'internet': ExpenseCategory.bills,
    'wifi': ExpenseCategory.bills,
    'phone': ExpenseCategory.bills,
    'mobile': ExpenseCategory.bills,
    'recharge': ExpenseCategory.bills,
    'utility': ExpenseCategory.bills,
    'utilities': ExpenseCategory.bills,
    'netflix': ExpenseCategory.bills,
    'spotify': ExpenseCategory.bills,
    'subscription': ExpenseCategory.bills,
    'subscriptions': ExpenseCategory.bills,
    'hosting': ExpenseCategory.bills,
    'domain': ExpenseCategory.bills,
    'insurance': ExpenseCategory.bills,

    // Shopping
    'shopping': ExpenseCategory.shopping,
    'shop': ExpenseCategory.shopping,
    'clothes': ExpenseCategory.shopping,
    'clothing': ExpenseCategory.shopping,
    'shirt': ExpenseCategory.shopping,
    'shoes': ExpenseCategory.shopping,
    'amazon': ExpenseCategory.shopping,
    'daraz': ExpenseCategory.shopping,
    'mall': ExpenseCategory.shopping,
    'gadget': ExpenseCategory.shopping,
    'electronics': ExpenseCategory.shopping,
    'book': ExpenseCategory.shopping,
    'books': ExpenseCategory.shopping,
    'gift': ExpenseCategory.shopping,
    'makeup': ExpenseCategory.shopping,
    'skincare': ExpenseCategory.shopping,
    'watch': ExpenseCategory.shopping,

    // Health
    'health': ExpenseCategory.health,
    'doctor': ExpenseCategory.health,
    'medicine': ExpenseCategory.health,
    'meds': ExpenseCategory.health,
    'pharmacy': ExpenseCategory.health,
    'hospital': ExpenseCategory.health,
    'clinic': ExpenseCategory.health,
    'dentist': ExpenseCategory.health,
    'gym': ExpenseCategory.health,
    'fitness': ExpenseCategory.health,
    'lab': ExpenseCategory.health,
    'vitamin': ExpenseCategory.health,
    'vitamins': ExpenseCategory.health,
    'checkup': ExpenseCategory.health,

    // Explicit fallback
    'other': ExpenseCategory.other,
  };

  /// Parses [input] into structured fields using [baseCurrency] as default.
  QuickAddParseResult parse(
    String input, {
    CurrencyCode baseCurrency = CurrencyCode.USD,
  }) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return QuickAddParseResult(
        rawInput: input,
        title: '',
        amountMinor: null,
        currency: baseCurrency,
        category: ExpenseCategory.other,
        hasExplicitCurrency: false,
        hasExplicitCategory: false,
        errorMessage: 'Enter an expense like "chai 250 food".',
      );
    }

    final rawTokens = trimmed.split(_whitespace);
    final titleTokens = <String>[];
    final removedCategoryTokens = <String>[];

    int? parsedAmountMinor;
    String? amountError;
    CurrencyCode currency = baseCurrency;
    bool hasExplicitCurrency = false;
    ExpenseCategory category = ExpenseCategory.other;
    bool hasExplicitCategory = false;

    for (final rawToken in rawTokens) {
      final normalized = _normalizeToken(rawToken);
      if (normalized.isEmpty) {
        continue;
      }

      // Check combined currency+amount tokens like "$12.50" or "250pkr".
      final prefixMatch = _currencySymbolPrefix.firstMatch(rawToken);
      if (prefixMatch != null && parsedAmountMinor == null) {
        final sym = prefixMatch.group(1)!.toLowerCase();
        final numPart = prefixMatch.group(2)!;
        final matchedCurrency = _currencyKeywords[sym];
        if (matchedCurrency != null) {
          currency = matchedCurrency;
          hasExplicitCurrency = true;
        }
        final amountResult = parseAmountMinor(numPart);
        parsedAmountMinor = amountResult.amountMinor;
        amountError ??= amountResult.error;
        continue;
      }

      final suffixMatch = _currencySymbolSuffix.firstMatch(rawToken);
      if (suffixMatch != null && parsedAmountMinor == null) {
        final numPart = suffixMatch.group(1)!;
        final sym = suffixMatch.group(2)!.toLowerCase();
        final matchedCurrency = _currencyKeywords[sym];
        if (matchedCurrency != null) {
          currency = matchedCurrency;
          hasExplicitCurrency = true;
        }
        final amountResult = parseAmountMinor(numPart);
        parsedAmountMinor = amountResult.amountMinor;
        amountError ??= amountResult.error;
        continue;
      }

      // Check standalone currency token.
      final matchedCurrency = _currencyKeywords[normalized];
      if (matchedCurrency != null && !hasExplicitCurrency) {
        currency = matchedCurrency;
        hasExplicitCurrency = true;
        continue;
      }

      // Check numeric amount token (including negative or scientific notation).
      if (parsedAmountMinor == null &&
          amountError == null &&
          (_numericLike.hasMatch(rawToken) ||
              _scientificNotation.hasMatch(rawToken))) {
        final amountResult = parseAmountMinor(rawToken);
        if (amountResult.amountMinor != null) {
          parsedAmountMinor = amountResult.amountMinor;
        } else {
          amountError = amountResult.error;
        }
        continue;
      }

      // Check category keyword.
      final matchedCategory = _categoryKeywords[normalized];
      if (matchedCategory != null && !hasExplicitCategory) {
        category = matchedCategory;
        hasExplicitCategory = true;
        if (_genericCategoryTokens.contains(normalized)) {
          removedCategoryTokens.add(rawToken);
          continue;
        }
      } else if (_genericCategoryTokens.contains(normalized)) {
        removedCategoryTokens.add(rawToken);
        continue;
      }

      titleTokens.add(rawToken);
    }

    final rawTitle = titleTokens.isNotEmpty
        ? titleTokens.join(' ')
        : (removedCategoryTokens.isNotEmpty
              ? removedCategoryTokens.first
              : (parsedAmountMinor != null ? 'Expense' : ''));

    final title = _formatTitle(rawTitle);

    final finalError =
        amountError ??
        (parsedAmountMinor == null ? 'Include a valid amount.' : null);

    return QuickAddParseResult(
      rawInput: input,
      title: title,
      amountMinor: finalError == null ? parsedAmountMinor : null,
      currency: currency,
      category: category,
      hasExplicitCurrency: hasExplicitCurrency,
      hasExplicitCategory: hasExplicitCategory,
      errorMessage: finalError,
    );
  }

  /// Parses an amount string strictly with integer math into 2-decimal minor units.
  ///
  /// Returns `(amountMinor: null, error: '...')` on invalid, zero, negative,
  /// overly precise (>2 decimals), or oversized input.
  static ({int? amountMinor, String? error}) parseAmountMinor(String raw) {
    final value = raw.trim();
    if (value.isEmpty) {
      return (amountMinor: null, error: 'Enter an amount.');
    }

    if (_scientificNotation.hasMatch(value)) {
      return (amountMinor: null, error: 'Amount is too large or invalid.');
    }

    if (_signedNumber.hasMatch(value)) {
      if (value.startsWith('-') || value.startsWith('−')) {
        return (amountMinor: null, error: 'Amount must be greater than zero.');
      }
      return (amountMinor: null, error: 'Enter a valid positive amount.');
    }

    if (!_validUnsignedAmount.hasMatch(value)) {
      return (amountMinor: null, error: 'Enter a valid amount.');
    }

    final sanitized = value.replaceAll(',', '');
    final parts = sanitized.split('.');
    if (parts.length > 2) {
      return (amountMinor: null, error: 'Enter a valid amount.');
    }

    final wholePart = parts[0];
    final fracPart = parts.length == 2 ? parts[1] : '';

    if (fracPart.length > 2) {
      return (amountMinor: null, error: 'Use at most 2 decimal places.');
    }

    // Strip leading zeros before checking max whole-digit length.
    final normalizedWhole = wholePart.replaceFirst(RegExp(r'^0+'), '');
    if (normalizedWhole.length > _maxWholeDigits) {
      return (amountMinor: null, error: 'Amount exceeds supported maximum.');
    }

    final whole = normalizedWhole.isEmpty ? 0 : int.tryParse(normalizedWhole);
    final paddedFrac = fracPart.padRight(2, '0');
    final cents = int.tryParse(paddedFrac);

    if (whole == null || cents == null) {
      return (amountMinor: null, error: 'Enter a valid amount.');
    }

    final minor = whole * 100 + cents;
    if (minor <= 0) {
      return (amountMinor: null, error: 'Amount must be greater than zero.');
    }
    if (minor > maxAmountMinor) {
      return (amountMinor: null, error: 'Amount exceeds supported maximum.');
    }

    return (amountMinor: minor, error: null);
  }

  static String _normalizeToken(String token) {
    final lower = token.toLowerCase();
    // Keep trailing dot only for "rs." currency shorthand.
    if (lower == 'rs.') {
      return lower;
    }
    return lower.replaceAll(RegExp(r'^[,;()\[\]]+|[,;()\[\]]+$'), '');
  }

  static String _formatTitle(String input) {
    final cleaned = input.trim().replaceAll(_whitespace, ' ');
    if (cleaned.isEmpty) {
      return '';
    }
    return cleaned[0].toUpperCase() + cleaned.substring(1);
  }
}
