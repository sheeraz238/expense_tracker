// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'recurring_bill.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$RecurringBill {

 String get id; String get title; int get amountMinor; CurrencyCode get currency; ExpenseCategory get category;/// Preferred day of the month the bill is due (`1..31`).
///
/// Months with fewer days safely clamp to their last day via
/// `BillScheduleHelper`.
 int get dueDayOfMonth; bool get isActive; bool get isDeleted; DateTime get updatedAt; SyncStatus get syncStatus; int get retryCount;
/// Create a copy of RecurringBill
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RecurringBillCopyWith<RecurringBill> get copyWith => _$RecurringBillCopyWithImpl<RecurringBill>(this as RecurringBill, _$identity);

  /// Serializes this RecurringBill to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as RecurringBill;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RecurringBill&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.amountMinor, _this.amountMinor) || other.amountMinor == _this.amountMinor)&&(identical(other.currency, _this.currency) || other.currency == _this.currency)&&(identical(other.category, _this.category) || other.category == _this.category)&&(identical(other.dueDayOfMonth, _this.dueDayOfMonth) || other.dueDayOfMonth == _this.dueDayOfMonth)&&(identical(other.isActive, _this.isActive) || other.isActive == _this.isActive)&&(identical(other.isDeleted, _this.isDeleted) || other.isDeleted == _this.isDeleted)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt)&&(identical(other.syncStatus, _this.syncStatus) || other.syncStatus == _this.syncStatus)&&(identical(other.retryCount, _this.retryCount) || other.retryCount == _this.retryCount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as RecurringBill;
  return Object.hash(runtimeType,_this.id,_this.title,_this.amountMinor,_this.currency,_this.category,_this.dueDayOfMonth,_this.isActive,_this.isDeleted,_this.updatedAt,_this.syncStatus,_this.retryCount);
}

@override
String toString() {
  final _this = this as RecurringBill;
  return 'RecurringBill(id: ${_this.id}, title: ${_this.title}, amountMinor: ${_this.amountMinor}, currency: ${_this.currency}, category: ${_this.category}, dueDayOfMonth: ${_this.dueDayOfMonth}, isActive: ${_this.isActive}, isDeleted: ${_this.isDeleted}, updatedAt: ${_this.updatedAt}, syncStatus: ${_this.syncStatus}, retryCount: ${_this.retryCount})';
}


}

/// @nodoc
abstract mixin class $RecurringBillCopyWith<$Res>  {
  factory $RecurringBillCopyWith(RecurringBill value, $Res Function(RecurringBill) _then) = _$RecurringBillCopyWithImpl;
@useResult
$Res call({
 String id, String title, int amountMinor, CurrencyCode currency, ExpenseCategory category, int dueDayOfMonth, bool isActive, bool isDeleted, DateTime updatedAt, SyncStatus syncStatus, int retryCount
});




}
/// @nodoc
class _$RecurringBillCopyWithImpl<$Res>
    implements $RecurringBillCopyWith<$Res> {
  _$RecurringBillCopyWithImpl(this._self, this._then);

  final RecurringBill _self;
  final $Res Function(RecurringBill) _then;

/// Create a copy of RecurringBill
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? title = null,Object? amountMinor = null,Object? currency = null,Object? category = null,Object? dueDayOfMonth = null,Object? isActive = null,Object? isDeleted = null,Object? updatedAt = null,Object? syncStatus = null,Object? retryCount = null,}) {
  return _then(RecurringBill(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as CurrencyCode,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as ExpenseCategory,dueDayOfMonth: null == dueDayOfMonth ? _self.dueDayOfMonth : dueDayOfMonth // ignore: cast_nullable_to_non_nullable
as int,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,isDeleted: null == isDeleted ? _self.isDeleted : isDeleted // ignore: cast_nullable_to_non_nullable
as bool,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,syncStatus: null == syncStatus ? _self.syncStatus : syncStatus // ignore: cast_nullable_to_non_nullable
as SyncStatus,retryCount: null == retryCount ? _self.retryCount : retryCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [RecurringBill].
extension RecurringBillPatterns on RecurringBill {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RecurringBill value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RecurringBill() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RecurringBill value)  $default,){
final _that = this;
switch (_that) {
case _RecurringBill():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RecurringBill value)?  $default,){
final _that = this;
switch (_that) {
case _RecurringBill() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String title,  int amountMinor,  CurrencyCode currency,  ExpenseCategory category,  int dueDayOfMonth,  bool isActive,  bool isDeleted,  DateTime updatedAt,  SyncStatus syncStatus,  int retryCount)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RecurringBill() when $default != null:
return $default(_that.id,_that.title,_that.amountMinor,_that.currency,_that.category,_that.dueDayOfMonth,_that.isActive,_that.isDeleted,_that.updatedAt,_that.syncStatus,_that.retryCount);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String title,  int amountMinor,  CurrencyCode currency,  ExpenseCategory category,  int dueDayOfMonth,  bool isActive,  bool isDeleted,  DateTime updatedAt,  SyncStatus syncStatus,  int retryCount)  $default,) {final _that = this;
switch (_that) {
case _RecurringBill():
return $default(_that.id,_that.title,_that.amountMinor,_that.currency,_that.category,_that.dueDayOfMonth,_that.isActive,_that.isDeleted,_that.updatedAt,_that.syncStatus,_that.retryCount);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String title,  int amountMinor,  CurrencyCode currency,  ExpenseCategory category,  int dueDayOfMonth,  bool isActive,  bool isDeleted,  DateTime updatedAt,  SyncStatus syncStatus,  int retryCount)?  $default,) {final _that = this;
switch (_that) {
case _RecurringBill() when $default != null:
return $default(_that.id,_that.title,_that.amountMinor,_that.currency,_that.category,_that.dueDayOfMonth,_that.isActive,_that.isDeleted,_that.updatedAt,_that.syncStatus,_that.retryCount);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RecurringBill implements RecurringBill {
  const _RecurringBill({required this.id, required this.title, required this.amountMinor, required this.currency, required this.category, required this.dueDayOfMonth, this.isActive = true, this.isDeleted = false, required this.updatedAt, this.syncStatus = SyncStatus.pending, this.retryCount = 0});
  factory _RecurringBill.fromJson(Map<String, dynamic> json) => _$RecurringBillFromJson(json);

@override final  String id;
@override final  String title;
@override final  int amountMinor;
@override final  CurrencyCode currency;
@override final  ExpenseCategory category;
/// Preferred day of the month the bill is due (`1..31`).
///
/// Months with fewer days safely clamp to their last day via
/// `BillScheduleHelper`.
@override final  int dueDayOfMonth;
@override@JsonKey() final  bool isActive;
@override@JsonKey() final  bool isDeleted;
@override final  DateTime updatedAt;
@override@JsonKey() final  SyncStatus syncStatus;
@override@JsonKey() final  int retryCount;

/// Create a copy of RecurringBill
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RecurringBillCopyWith<_RecurringBill> get copyWith => __$RecurringBillCopyWithImpl<_RecurringBill>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RecurringBillToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _RecurringBill&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&(identical(other.amountMinor, amountMinor) || other.amountMinor == amountMinor)&&(identical(other.currency, currency) || other.currency == currency)&&(identical(other.category, category) || other.category == category)&&(identical(other.dueDayOfMonth, dueDayOfMonth) || other.dueDayOfMonth == dueDayOfMonth)&&(identical(other.isActive, isActive) || other.isActive == isActive)&&(identical(other.isDeleted, isDeleted) || other.isDeleted == isDeleted)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.syncStatus, syncStatus) || other.syncStatus == syncStatus)&&(identical(other.retryCount, retryCount) || other.retryCount == retryCount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,title,amountMinor,currency,category,dueDayOfMonth,isActive,isDeleted,updatedAt,syncStatus,retryCount);
}

@override
String toString() {
    return 'RecurringBill(id: $id, title: $title, amountMinor: $amountMinor, currency: $currency, category: $category, dueDayOfMonth: $dueDayOfMonth, isActive: $isActive, isDeleted: $isDeleted, updatedAt: $updatedAt, syncStatus: $syncStatus, retryCount: $retryCount)';
}


}

/// @nodoc
abstract mixin class _$RecurringBillCopyWith<$Res> implements $RecurringBillCopyWith<$Res> {
  factory _$RecurringBillCopyWith(_RecurringBill value, $Res Function(_RecurringBill) _then) = __$RecurringBillCopyWithImpl;
@override @useResult
$Res call({
 String id, String title, int amountMinor, CurrencyCode currency, ExpenseCategory category, int dueDayOfMonth, bool isActive, bool isDeleted, DateTime updatedAt, SyncStatus syncStatus, int retryCount
});




}
/// @nodoc
class __$RecurringBillCopyWithImpl<$Res>
    implements _$RecurringBillCopyWith<$Res> {
  __$RecurringBillCopyWithImpl(this._self, this._then);

  final _RecurringBill _self;
  final $Res Function(_RecurringBill) _then;

/// Create a copy of RecurringBill
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? title = null,Object? amountMinor = null,Object? currency = null,Object? category = null,Object? dueDayOfMonth = null,Object? isActive = null,Object? isDeleted = null,Object? updatedAt = null,Object? syncStatus = null,Object? retryCount = null,}) {
  return _then(_RecurringBill(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as CurrencyCode,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as ExpenseCategory,dueDayOfMonth: null == dueDayOfMonth ? _self.dueDayOfMonth : dueDayOfMonth // ignore: cast_nullable_to_non_nullable
as int,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,isDeleted: null == isDeleted ? _self.isDeleted : isDeleted // ignore: cast_nullable_to_non_nullable
as bool,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,syncStatus: null == syncStatus ? _self.syncStatus : syncStatus // ignore: cast_nullable_to_non_nullable
as SyncStatus,retryCount: null == retryCount ? _self.retryCount : retryCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
