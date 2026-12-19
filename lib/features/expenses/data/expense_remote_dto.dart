import '../domain/expense.dart';
import '../domain/expense_enums.dart';

/// Pure mapping between the domain [Expense] and the Supabase `public.expenses`
/// JSON row shape.
///
/// Does not import Supabase or Flutter so it remains trivially unit testable.
abstract final class ExpenseRemoteDto {
  static Map<String, dynamic> toRemoteJson(Expense expense, String userId) {
    return <String, dynamic>{
      'id': expense.id,
      'user_id': userId,
      'title': expense.title,
      'amount_minor': expense.amountMinor,
      'currency_code': expense.currency.code,
      'category': expense.category.name,
      'expense_date': expense.expenseDate.toUtc().toIso8601String(),
      // Explicitly included even when null so clearing/removing a receipt
      // propagates to the remote row.
      'receipt_remote_path': expense.receiptRemotePath,
      'warranty_expires_at': expense.warrantyExpiresAt
          ?.toUtc()
          .toIso8601String(),
      'is_deleted': expense.isDeleted,
      'updated_at': expense.updatedAt.toUtc().toIso8601String(),
    };
  }

  static Expense fromRemoteJson(Map<String, dynamic> json) {
    return Expense(
      id: _requireString(json, 'id'),
      title: _requireString(json, 'title'),
      amountMinor: _parseAmountMinor(json['amount_minor']),
      currency: _parseCurrency(_requireString(json, 'currency_code')),
      category: _parseCategory(_requireString(json, 'category')),
      expenseDate: _parseRequiredDate(json['expense_date'], 'expense_date'),
      receiptRemotePath: _parseNullableString(json['receipt_remote_path']),
      warrantyExpiresAt: _parseNullableDate(
        json['warranty_expires_at'],
        'warranty_expires_at',
      ),
      isDeleted: json['is_deleted'] == true,
      updatedAt: _parseRequiredDate(json['updated_at'], 'updated_at'),
      syncStatus: SyncStatus.synced,
      retryCount: 0,
    );
  }

  static String _requireString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is String) {
      return value;
    }
    throw FormatException('Expected string for "$key", got $value.');
  }

  static String? _parseNullableString(Object? raw) {
    if (raw == null) {
      return null;
    }
    if (raw is String) {
      return raw;
    }
    throw FormatException('Expected string or null, got $raw.');
  }

  static int _parseAmountMinor(Object? raw) {
    if (raw is int) {
      return raw;
    }
    if (raw is num) {
      return raw.toInt();
    }
    throw FormatException('Expected integer amount_minor, got $raw.');
  }

  static CurrencyCode _parseCurrency(String raw) {
    return CurrencyCode.values.firstWhere(
      (code) => code.code == raw,
      orElse: () => throw FormatException('Unknown currency code: $raw'),
    );
  }

  static ExpenseCategory _parseCategory(String raw) {
    return ExpenseCategory.values.firstWhere(
      (category) => category.name == raw,
      orElse: () => ExpenseCategory.other,
    );
  }

  static DateTime _parseRequiredDate(Object? raw, String field) {
    if (raw is! String) {
      throw FormatException('Expected ISO date string for "$field", got $raw.');
    }
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      throw FormatException('Invalid ISO date for "$field": $raw');
    }
    return parsed.toUtc();
  }

  static DateTime? _parseNullableDate(Object? raw, String field) {
    if (raw == null) {
      return null;
    }
    return _parseRequiredDate(raw, field);
  }
}
