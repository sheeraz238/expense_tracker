// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'expense.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Expense _$ExpenseFromJson(Map<String, dynamic> json) => _Expense(
  id: json['id'] as String,
  title: json['title'] as String,
  amountMinor: (json['amountMinor'] as num).toInt(),
  currency: $enumDecode(_$CurrencyCodeEnumMap, json['currency']),
  category: $enumDecode(_$ExpenseCategoryEnumMap, json['category']),
  expenseDate: DateTime.parse(json['expenseDate'] as String),
  receiptLocalPath: json['receiptLocalPath'] as String?,
  receiptRemotePath: json['receiptRemotePath'] as String?,
  warrantyExpiresAt: json['warrantyExpiresAt'] == null
      ? null
      : DateTime.parse(json['warrantyExpiresAt'] as String),
  isDeleted: json['isDeleted'] as bool? ?? false,
  updatedAt: DateTime.parse(json['updatedAt'] as String),
  syncStatus:
      $enumDecodeNullable(_$SyncStatusEnumMap, json['syncStatus']) ??
      SyncStatus.pending,
  retryCount: (json['retryCount'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$ExpenseToJson(_Expense instance) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'amountMinor': instance.amountMinor,
  'currency': _$CurrencyCodeEnumMap[instance.currency]!,
  'category': _$ExpenseCategoryEnumMap[instance.category]!,
  'expenseDate': instance.expenseDate.toIso8601String(),
  'receiptLocalPath': instance.receiptLocalPath,
  'receiptRemotePath': instance.receiptRemotePath,
  'warrantyExpiresAt': instance.warrantyExpiresAt?.toIso8601String(),
  'isDeleted': instance.isDeleted,
  'updatedAt': instance.updatedAt.toIso8601String(),
  'syncStatus': _$SyncStatusEnumMap[instance.syncStatus]!,
  'retryCount': instance.retryCount,
};

const _$CurrencyCodeEnumMap = {
  CurrencyCode.USD: 'USD',
  CurrencyCode.EUR: 'EUR',
  CurrencyCode.GBP: 'GBP',
  CurrencyCode.PKR: 'PKR',
};

const _$ExpenseCategoryEnumMap = {
  ExpenseCategory.food: 'food',
  ExpenseCategory.transport: 'transport',
  ExpenseCategory.bills: 'bills',
  ExpenseCategory.shopping: 'shopping',
  ExpenseCategory.health: 'health',
  ExpenseCategory.other: 'other',
};

const _$SyncStatusEnumMap = {
  SyncStatus.pending: 'pending',
  SyncStatus.synced: 'synced',
  SyncStatus.failed: 'failed',
};
