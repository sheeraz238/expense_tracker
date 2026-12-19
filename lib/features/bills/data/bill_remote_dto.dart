import '../../expenses/domain/expense_enums.dart';
import '../domain/recurring_bill.dart';

/// Pure mapping between the domain [RecurringBill] and the Supabase
/// `public.recurring_bills` JSON row shape.
///
/// Does not import Supabase or Flutter so it remains trivially unit testable.
abstract final class BillRemoteDto {
  static Map<String, dynamic> toRemoteJson(RecurringBill bill, String userId) {
    return <String, dynamic>{
      'id': bill.id,
      'user_id': userId,
      'title': bill.title,
      'amount_minor': bill.amountMinor,
      'currency_code': bill.currency.code,
      'category': bill.category.name,
      'due_day_of_month': bill.dueDayOfMonth,
      'is_active': bill.isActive,
      'is_deleted': bill.isDeleted,
      'updated_at': bill.updatedAt.toUtc().toIso8601String(),
    };
  }

  static RecurringBill fromRemoteJson(Map<String, dynamic> json) {
    return RecurringBill(
      id: _requireString(json, 'id'),
      title: _requireString(json, 'title'),
      amountMinor: _parseInt(json['amount_minor'], 'amount_minor'),
      currency: _parseCurrency(_requireString(json, 'currency_code')),
      category: _parseCategory(_requireString(json, 'category')),
      dueDayOfMonth: _parseInt(json['due_day_of_month'], 'due_day_of_month'),
      isActive: _requireBool(json['is_active'], 'is_active'),
      isDeleted: _requireBool(json['is_deleted'], 'is_deleted'),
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

  static int _parseInt(Object? raw, String field) {
    if (raw is int) {
      return raw;
    }
    if (raw is num) {
      return raw.toInt();
    }
    throw FormatException('Expected integer $field, got $raw.');
  }

  static bool _requireBool(Object? raw, String field) {
    if (raw is bool) {
      return raw;
    }
    throw FormatException('Expected boolean for "$field", got $raw.');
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
}
