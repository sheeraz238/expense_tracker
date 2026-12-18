// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'expense.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Expense {

 String get id; String get title; int get amountMinor; CurrencyCode get currency; ExpenseCategory get category; DateTime get expenseDate; String? get receiptLocalPath; String? get receiptRemotePath; DateTime? get warrantyExpiresAt; bool get isDeleted; DateTime get updatedAt; SyncStatus get syncStatus; int get retryCount;
/// Create a copy of Expense
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ExpenseCopyWith<Expense> get copyWith => _$ExpenseCopyWithImpl<Expense>(this as Expense, _$identity);

  /// Serializes this Expense to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Expense;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Expense&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.amountMinor, _this.amountMinor) || other.amountMinor == _this.amountMinor)&&(identical(other.currency, _this.currency) || other.currency == _this.currency)&&(identical(other.category, _this.category) || other.category == _this.category)&&(identical(other.expenseDate, _this.expenseDate) || other.expenseDate == _this.expenseDate)&&(identical(other.receiptLocalPath, _this.receiptLocalPath) || other.receiptLocalPath == _this.receiptLocalPath)&&(identical(other.receiptRemotePath, _this.receiptRemotePath) || other.receiptRemotePath == _this.receiptRemotePath)&&(identical(other.warrantyExpiresAt, _this.warrantyExpiresAt) || other.warrantyExpiresAt == _this.warrantyExpiresAt)&&(identical(other.isDeleted, _this.isDeleted) || other.isDeleted == _this.isDeleted)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt)&&(identical(other.syncStatus, _this.syncStatus) || other.syncStatus == _this.syncStatus)&&(identical(other.retryCount, _this.retryCount) || other.retryCount == _this.retryCount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Expense;
  return Object.hash(runtimeType,_this.id,_this.title,_this.amountMinor,_this.currency,_this.category,_this.expenseDate,_this.receiptLocalPath,_this.receiptRemotePath,_this.warrantyExpiresAt,_this.isDeleted,_this.updatedAt,_this.syncStatus,_this.retryCount);
}

@override
String toString() {
  final _this = this as Expense;
  return 'Expense(id: ${_this.id}, title: ${_this.title}, amountMinor: ${_this.amountMinor}, currency: ${_this.currency}, category: ${_this.category}, expenseDate: ${_this.expenseDate}, receiptLocalPath: ${_this.receiptLocalPath}, receiptRemotePath: ${_this.receiptRemotePath}, warrantyExpiresAt: ${_this.warrantyExpiresAt}, isDeleted: ${_this.isDeleted}, updatedAt: ${_this.updatedAt}, syncStatus: ${_this.syncStatus}, retryCount: ${_this.retryCount})';
}


}

/// @nodoc
abstract mixin class $ExpenseCopyWith<$Res>  {
  factory $ExpenseCopyWith(Expense value, $Res Function(Expense) _then) = _$ExpenseCopyWithImpl;
@useResult
$Res call({
 String id, String title, int amountMinor, CurrencyCode currency, ExpenseCategory category, DateTime expenseDate, String? receiptLocalPath, String? receiptRemotePath, DateTime? warrantyExpiresAt, bool isDeleted, DateTime updatedAt, SyncStatus syncStatus, int retryCount
});




}
/// @nodoc
class _$ExpenseCopyWithImpl<$Res>
    implements $ExpenseCopyWith<$Res> {
  _$ExpenseCopyWithImpl(this._self, this._then);

  final Expense _self;
  final $Res Function(Expense) _then;

/// Create a copy of Expense
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? title = null,Object? amountMinor = null,Object? currency = null,Object? category = null,Object? expenseDate = null,Object? receiptLocalPath = freezed,Object? receiptRemotePath = freezed,Object? warrantyExpiresAt = freezed,Object? isDeleted = null,Object? updatedAt = null,Object? syncStatus = null,Object? retryCount = null,}) {
  return _then(Expense(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as CurrencyCode,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as ExpenseCategory,expenseDate: null == expenseDate ? _self.expenseDate : expenseDate // ignore: cast_nullable_to_non_nullable
as DateTime,receiptLocalPath: freezed == receiptLocalPath ? _self.receiptLocalPath : receiptLocalPath // ignore: cast_nullable_to_non_nullable
as String?,receiptRemotePath: freezed == receiptRemotePath ? _self.receiptRemotePath : receiptRemotePath // ignore: cast_nullable_to_non_nullable
as String?,warrantyExpiresAt: freezed == warrantyExpiresAt ? _self.warrantyExpiresAt : warrantyExpiresAt // ignore: cast_nullable_to_non_nullable
as DateTime?,isDeleted: null == isDeleted ? _self.isDeleted : isDeleted // ignore: cast_nullable_to_non_nullable
as bool,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,syncStatus: null == syncStatus ? _self.syncStatus : syncStatus // ignore: cast_nullable_to_non_nullable
as SyncStatus,retryCount: null == retryCount ? _self.retryCount : retryCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [Expense].
extension ExpensePatterns on Expense {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Expense value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Expense() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Expense value)  $default,){
final _that = this;
switch (_that) {
case _Expense():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Expense value)?  $default,){
final _that = this;
switch (_that) {
case _Expense() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String title,  int amountMinor,  CurrencyCode currency,  ExpenseCategory category,  DateTime expenseDate,  String? receiptLocalPath,  String? receiptRemotePath,  DateTime? warrantyExpiresAt,  bool isDeleted,  DateTime updatedAt,  SyncStatus syncStatus,  int retryCount)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Expense() when $default != null:
return $default(_that.id,_that.title,_that.amountMinor,_that.currency,_that.category,_that.expenseDate,_that.receiptLocalPath,_that.receiptRemotePath,_that.warrantyExpiresAt,_that.isDeleted,_that.updatedAt,_that.syncStatus,_that.retryCount);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String title,  int amountMinor,  CurrencyCode currency,  ExpenseCategory category,  DateTime expenseDate,  String? receiptLocalPath,  String? receiptRemotePath,  DateTime? warrantyExpiresAt,  bool isDeleted,  DateTime updatedAt,  SyncStatus syncStatus,  int retryCount)  $default,) {final _that = this;
switch (_that) {
case _Expense():
return $default(_that.id,_that.title,_that.amountMinor,_that.currency,_that.category,_that.expenseDate,_that.receiptLocalPath,_that.receiptRemotePath,_that.warrantyExpiresAt,_that.isDeleted,_that.updatedAt,_that.syncStatus,_that.retryCount);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String title,  int amountMinor,  CurrencyCode currency,  ExpenseCategory category,  DateTime expenseDate,  String? receiptLocalPath,  String? receiptRemotePath,  DateTime? warrantyExpiresAt,  bool isDeleted,  DateTime updatedAt,  SyncStatus syncStatus,  int retryCount)?  $default,) {final _that = this;
switch (_that) {
case _Expense() when $default != null:
return $default(_that.id,_that.title,_that.amountMinor,_that.currency,_that.category,_that.expenseDate,_that.receiptLocalPath,_that.receiptRemotePath,_that.warrantyExpiresAt,_that.isDeleted,_that.updatedAt,_that.syncStatus,_that.retryCount);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Expense implements Expense {
  const _Expense({required this.id, required this.title, required this.amountMinor, required this.currency, required this.category, required this.expenseDate, this.receiptLocalPath, this.receiptRemotePath, this.warrantyExpiresAt, this.isDeleted = false, required this.updatedAt, this.syncStatus = SyncStatus.pending, this.retryCount = 0});
  factory _Expense.fromJson(Map<String, dynamic> json) => _$ExpenseFromJson(json);

@override final  String id;
@override final  String title;
@override final  int amountMinor;
@override final  CurrencyCode currency;
@override final  ExpenseCategory category;
@override final  DateTime expenseDate;
@override final  String? receiptLocalPath;
@override final  String? receiptRemotePath;
@override final  DateTime? warrantyExpiresAt;
@override@JsonKey() final  bool isDeleted;
@override final  DateTime updatedAt;
@override@JsonKey() final  SyncStatus syncStatus;
@override@JsonKey() final  int retryCount;

/// Create a copy of Expense
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ExpenseCopyWith<_Expense> get copyWith => __$ExpenseCopyWithImpl<_Expense>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ExpenseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Expense&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&(identical(other.amountMinor, amountMinor) || other.amountMinor == amountMinor)&&(identical(other.currency, currency) || other.currency == currency)&&(identical(other.category, category) || other.category == category)&&(identical(other.expenseDate, expenseDate) || other.expenseDate == expenseDate)&&(identical(other.receiptLocalPath, receiptLocalPath) || other.receiptLocalPath == receiptLocalPath)&&(identical(other.receiptRemotePath, receiptRemotePath) || other.receiptRemotePath == receiptRemotePath)&&(identical(other.warrantyExpiresAt, warrantyExpiresAt) || other.warrantyExpiresAt == warrantyExpiresAt)&&(identical(other.isDeleted, isDeleted) || other.isDeleted == isDeleted)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.syncStatus, syncStatus) || other.syncStatus == syncStatus)&&(identical(other.retryCount, retryCount) || other.retryCount == retryCount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,title,amountMinor,currency,category,expenseDate,receiptLocalPath,receiptRemotePath,warrantyExpiresAt,isDeleted,updatedAt,syncStatus,retryCount);
}

@override
String toString() {
    return 'Expense(id: $id, title: $title, amountMinor: $amountMinor, currency: $currency, category: $category, expenseDate: $expenseDate, receiptLocalPath: $receiptLocalPath, receiptRemotePath: $receiptRemotePath, warrantyExpiresAt: $warrantyExpiresAt, isDeleted: $isDeleted, updatedAt: $updatedAt, syncStatus: $syncStatus, retryCount: $retryCount)';
}


}

/// @nodoc
abstract mixin class _$ExpenseCopyWith<$Res> implements $ExpenseCopyWith<$Res> {
  factory _$ExpenseCopyWith(_Expense value, $Res Function(_Expense) _then) = __$ExpenseCopyWithImpl;
@override @useResult
$Res call({
 String id, String title, int amountMinor, CurrencyCode currency, ExpenseCategory category, DateTime expenseDate, String? receiptLocalPath, String? receiptRemotePath, DateTime? warrantyExpiresAt, bool isDeleted, DateTime updatedAt, SyncStatus syncStatus, int retryCount
});




}
/// @nodoc
class __$ExpenseCopyWithImpl<$Res>
    implements _$ExpenseCopyWith<$Res> {
  __$ExpenseCopyWithImpl(this._self, this._then);

  final _Expense _self;
  final $Res Function(_Expense) _then;

/// Create a copy of Expense
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? title = null,Object? amountMinor = null,Object? currency = null,Object? category = null,Object? expenseDate = null,Object? receiptLocalPath = freezed,Object? receiptRemotePath = freezed,Object? warrantyExpiresAt = freezed,Object? isDeleted = null,Object? updatedAt = null,Object? syncStatus = null,Object? retryCount = null,}) {
  return _then(_Expense(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as CurrencyCode,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as ExpenseCategory,expenseDate: null == expenseDate ? _self.expenseDate : expenseDate // ignore: cast_nullable_to_non_nullable
as DateTime,receiptLocalPath: freezed == receiptLocalPath ? _self.receiptLocalPath : receiptLocalPath // ignore: cast_nullable_to_non_nullable
as String?,receiptRemotePath: freezed == receiptRemotePath ? _self.receiptRemotePath : receiptRemotePath // ignore: cast_nullable_to_non_nullable
as String?,warrantyExpiresAt: freezed == warrantyExpiresAt ? _self.warrantyExpiresAt : warrantyExpiresAt // ignore: cast_nullable_to_non_nullable
as DateTime?,isDeleted: null == isDeleted ? _self.isDeleted : isDeleted // ignore: cast_nullable_to_non_nullable
as bool,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,syncStatus: null == syncStatus ? _self.syncStatus : syncStatus // ignore: cast_nullable_to_non_nullable
as SyncStatus,retryCount: null == retryCount ? _self.retryCount : retryCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
