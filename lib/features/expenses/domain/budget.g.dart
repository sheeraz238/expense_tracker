// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'budget.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Budget _$BudgetFromJson(Map<String, dynamic> json) => _Budget(
  id: json['id'] as String,
  monthKey: json['monthKey'] as String,
  limitMinor: (json['limitMinor'] as num).toInt(),
  currency: $enumDecode(_$CurrencyCodeEnumMap, json['currency']),
);

Map<String, dynamic> _$BudgetToJson(_Budget instance) => <String, dynamic>{
  'id': instance.id,
  'monthKey': instance.monthKey,
  'limitMinor': instance.limitMinor,
  'currency': _$CurrencyCodeEnumMap[instance.currency]!,
};

const _$CurrencyCodeEnumMap = {
  CurrencyCode.USD: 'USD',
  CurrencyCode.EUR: 'EUR',
  CurrencyCode.GBP: 'GBP',
  CurrencyCode.PKR: 'PKR',
};
