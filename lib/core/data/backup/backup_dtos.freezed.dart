// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'backup_dtos.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$BackupSettings {

 String get name; String? get phone; String get address; num get defaultInterestRate; String? get defaultItemCategory;
/// Create a copy of BackupSettings
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupSettingsCopyWith<BackupSettings> get copyWith => _$BackupSettingsCopyWithImpl<BackupSettings>(this as BackupSettings, _$identity);

  /// Serializes this BackupSettings to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupSettings;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupSettings&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.phone, _this.phone) || other.phone == _this.phone)&&(identical(other.address, _this.address) || other.address == _this.address)&&(identical(other.defaultInterestRate, _this.defaultInterestRate) || other.defaultInterestRate == _this.defaultInterestRate)&&(identical(other.defaultItemCategory, _this.defaultItemCategory) || other.defaultItemCategory == _this.defaultItemCategory));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupSettings;
  return Object.hash(runtimeType,_this.name,_this.phone,_this.address,_this.defaultInterestRate,_this.defaultItemCategory);
}

@override
String toString() {
  final _this = this as BackupSettings;
  return 'BackupSettings(name: ${_this.name}, phone: ${_this.phone}, address: ${_this.address}, defaultInterestRate: ${_this.defaultInterestRate}, defaultItemCategory: ${_this.defaultItemCategory})';
}


}

/// @nodoc
abstract mixin class $BackupSettingsCopyWith<$Res>  {
  factory $BackupSettingsCopyWith(BackupSettings value, $Res Function(BackupSettings) _then) = _$BackupSettingsCopyWithImpl;
@useResult
$Res call({
 String name, String? phone, String address, num defaultInterestRate, String? defaultItemCategory
});




}
/// @nodoc
class _$BackupSettingsCopyWithImpl<$Res>
    implements $BackupSettingsCopyWith<$Res> {
  _$BackupSettingsCopyWithImpl(this._self, this._then);

  final BackupSettings _self;
  final $Res Function(BackupSettings) _then;

/// Create a copy of BackupSettings
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? phone = freezed,Object? address = null,Object? defaultInterestRate = null,Object? defaultItemCategory = freezed,}) {
  return _then(BackupSettings(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String,defaultInterestRate: null == defaultInterestRate ? _self.defaultInterestRate : defaultInterestRate // ignore: cast_nullable_to_non_nullable
as num,defaultItemCategory: freezed == defaultItemCategory ? _self.defaultItemCategory : defaultItemCategory // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupSettings].
extension BackupSettingsPatterns on BackupSettings {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupSettings value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupSettings() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupSettings value)  $default,){
final _that = this;
switch (_that) {
case _BackupSettings():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupSettings value)?  $default,){
final _that = this;
switch (_that) {
case _BackupSettings() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  String? phone,  String address,  num defaultInterestRate,  String? defaultItemCategory)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupSettings() when $default != null:
return $default(_that.name,_that.phone,_that.address,_that.defaultInterestRate,_that.defaultItemCategory);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  String? phone,  String address,  num defaultInterestRate,  String? defaultItemCategory)  $default,) {final _that = this;
switch (_that) {
case _BackupSettings():
return $default(_that.name,_that.phone,_that.address,_that.defaultInterestRate,_that.defaultItemCategory);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  String? phone,  String address,  num defaultInterestRate,  String? defaultItemCategory)?  $default,) {final _that = this;
switch (_that) {
case _BackupSettings() when $default != null:
return $default(_that.name,_that.phone,_that.address,_that.defaultInterestRate,_that.defaultItemCategory);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupSettings implements BackupSettings {
  const _BackupSettings({this.name = '', this.phone, this.address = '', this.defaultInterestRate = 0, this.defaultItemCategory});
  factory _BackupSettings.fromJson(Map<String, dynamic> json) => _$BackupSettingsFromJson(json);

@override@JsonKey() final  String name;
@override final  String? phone;
@override@JsonKey() final  String address;
@override@JsonKey() final  num defaultInterestRate;
@override final  String? defaultItemCategory;

/// Create a copy of BackupSettings
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupSettingsCopyWith<_BackupSettings> get copyWith => __$BackupSettingsCopyWithImpl<_BackupSettings>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupSettingsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupSettings&&(identical(other.name, name) || other.name == name)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.address, address) || other.address == address)&&(identical(other.defaultInterestRate, defaultInterestRate) || other.defaultInterestRate == defaultInterestRate)&&(identical(other.defaultItemCategory, defaultItemCategory) || other.defaultItemCategory == defaultItemCategory));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,name,phone,address,defaultInterestRate,defaultItemCategory);
}

@override
String toString() {
    return 'BackupSettings(name: $name, phone: $phone, address: $address, defaultInterestRate: $defaultInterestRate, defaultItemCategory: $defaultItemCategory)';
}


}

/// @nodoc
abstract mixin class _$BackupSettingsCopyWith<$Res> implements $BackupSettingsCopyWith<$Res> {
  factory _$BackupSettingsCopyWith(_BackupSettings value, $Res Function(_BackupSettings) _then) = __$BackupSettingsCopyWithImpl;
@override @useResult
$Res call({
 String name, String? phone, String address, num defaultInterestRate, String? defaultItemCategory
});




}
/// @nodoc
class __$BackupSettingsCopyWithImpl<$Res>
    implements _$BackupSettingsCopyWith<$Res> {
  __$BackupSettingsCopyWithImpl(this._self, this._then);

  final _BackupSettings _self;
  final $Res Function(_BackupSettings) _then;

/// Create a copy of BackupSettings
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? phone = freezed,Object? address = null,Object? defaultInterestRate = null,Object? defaultItemCategory = freezed,}) {
  return _then(_BackupSettings(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String,defaultInterestRate: null == defaultInterestRate ? _self.defaultInterestRate : defaultInterestRate // ignore: cast_nullable_to_non_nullable
as num,defaultItemCategory: freezed == defaultItemCategory ? _self.defaultItemCategory : defaultItemCategory // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$BackupItemRate {

 String? get id; String get itemCategory; num get ratePerUnit; String get effectiveDate; Object? get updatedAt;
/// Create a copy of BackupItemRate
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupItemRateCopyWith<BackupItemRate> get copyWith => _$BackupItemRateCopyWithImpl<BackupItemRate>(this as BackupItemRate, _$identity);

  /// Serializes this BackupItemRate to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupItemRate;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupItemRate&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.itemCategory, _this.itemCategory) || other.itemCategory == _this.itemCategory)&&(identical(other.ratePerUnit, _this.ratePerUnit) || other.ratePerUnit == _this.ratePerUnit)&&(identical(other.effectiveDate, _this.effectiveDate) || other.effectiveDate == _this.effectiveDate)&&const DeepCollectionEquality().equals(other.updatedAt, _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupItemRate;
  return Object.hash(runtimeType,_this.id,_this.itemCategory,_this.ratePerUnit,_this.effectiveDate,const DeepCollectionEquality().hash(_this.updatedAt));
}

@override
String toString() {
  final _this = this as BackupItemRate;
  return 'BackupItemRate(id: ${_this.id}, itemCategory: ${_this.itemCategory}, ratePerUnit: ${_this.ratePerUnit}, effectiveDate: ${_this.effectiveDate}, updatedAt: ${_this.updatedAt})';
}


}

/// @nodoc
abstract mixin class $BackupItemRateCopyWith<$Res>  {
  factory $BackupItemRateCopyWith(BackupItemRate value, $Res Function(BackupItemRate) _then) = _$BackupItemRateCopyWithImpl;
@useResult
$Res call({
 String? id, String itemCategory, num ratePerUnit, String effectiveDate, Object? updatedAt
});




}
/// @nodoc
class _$BackupItemRateCopyWithImpl<$Res>
    implements $BackupItemRateCopyWith<$Res> {
  _$BackupItemRateCopyWithImpl(this._self, this._then);

  final BackupItemRate _self;
  final $Res Function(BackupItemRate) _then;

/// Create a copy of BackupItemRate
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? itemCategory = null,Object? ratePerUnit = null,Object? effectiveDate = null,Object? updatedAt = freezed,}) {
  return _then(BackupItemRate(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,itemCategory: null == itemCategory ? _self.itemCategory : itemCategory // ignore: cast_nullable_to_non_nullable
as String,ratePerUnit: null == ratePerUnit ? _self.ratePerUnit : ratePerUnit // ignore: cast_nullable_to_non_nullable
as num,effectiveDate: null == effectiveDate ? _self.effectiveDate : effectiveDate // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt ,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupItemRate].
extension BackupItemRatePatterns on BackupItemRate {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupItemRate value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupItemRate() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupItemRate value)  $default,){
final _that = this;
switch (_that) {
case _BackupItemRate():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupItemRate value)?  $default,){
final _that = this;
switch (_that) {
case _BackupItemRate() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id,  String itemCategory,  num ratePerUnit,  String effectiveDate,  Object? updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupItemRate() when $default != null:
return $default(_that.id,_that.itemCategory,_that.ratePerUnit,_that.effectiveDate,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id,  String itemCategory,  num ratePerUnit,  String effectiveDate,  Object? updatedAt)  $default,) {final _that = this;
switch (_that) {
case _BackupItemRate():
return $default(_that.id,_that.itemCategory,_that.ratePerUnit,_that.effectiveDate,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id,  String itemCategory,  num ratePerUnit,  String effectiveDate,  Object? updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _BackupItemRate() when $default != null:
return $default(_that.id,_that.itemCategory,_that.ratePerUnit,_that.effectiveDate,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupItemRate implements BackupItemRate {
  const _BackupItemRate({this.id, required this.itemCategory, required this.ratePerUnit, required this.effectiveDate, this.updatedAt});
  factory _BackupItemRate.fromJson(Map<String, dynamic> json) => _$BackupItemRateFromJson(json);

@override final  String? id;
@override final  String itemCategory;
@override final  num ratePerUnit;
@override final  String effectiveDate;
@override final  Object? updatedAt;

/// Create a copy of BackupItemRate
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupItemRateCopyWith<_BackupItemRate> get copyWith => __$BackupItemRateCopyWithImpl<_BackupItemRate>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupItemRateToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupItemRate&&(identical(other.id, id) || other.id == id)&&(identical(other.itemCategory, itemCategory) || other.itemCategory == itemCategory)&&(identical(other.ratePerUnit, ratePerUnit) || other.ratePerUnit == ratePerUnit)&&(identical(other.effectiveDate, effectiveDate) || other.effectiveDate == effectiveDate)&&const DeepCollectionEquality().equals(other.updatedAt, updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,itemCategory,ratePerUnit,effectiveDate,const DeepCollectionEquality().hash(updatedAt));
}

@override
String toString() {
    return 'BackupItemRate(id: $id, itemCategory: $itemCategory, ratePerUnit: $ratePerUnit, effectiveDate: $effectiveDate, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$BackupItemRateCopyWith<$Res> implements $BackupItemRateCopyWith<$Res> {
  factory _$BackupItemRateCopyWith(_BackupItemRate value, $Res Function(_BackupItemRate) _then) = __$BackupItemRateCopyWithImpl;
@override @useResult
$Res call({
 String? id, String itemCategory, num ratePerUnit, String effectiveDate, Object? updatedAt
});




}
/// @nodoc
class __$BackupItemRateCopyWithImpl<$Res>
    implements _$BackupItemRateCopyWith<$Res> {
  __$BackupItemRateCopyWithImpl(this._self, this._then);

  final _BackupItemRate _self;
  final $Res Function(_BackupItemRate) _then;

/// Create a copy of BackupItemRate
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? itemCategory = null,Object? ratePerUnit = null,Object? effectiveDate = null,Object? updatedAt = freezed,}) {
  return _then(_BackupItemRate(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,itemCategory: null == itemCategory ? _self.itemCategory : itemCategory // ignore: cast_nullable_to_non_nullable
as String,ratePerUnit: null == ratePerUnit ? _self.ratePerUnit : ratePerUnit // ignore: cast_nullable_to_non_nullable
as num,effectiveDate: null == effectiveDate ? _self.effectiveDate : effectiveDate // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt ,
  ));
}


}


/// @nodoc
mixin _$BackupBorrower {

 String? get id; String get displayId; String get name; String? get phone; String get address; String? get photoFile; Object? get createdAt; Object? get updatedAt;
/// Create a copy of BackupBorrower
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupBorrowerCopyWith<BackupBorrower> get copyWith => _$BackupBorrowerCopyWithImpl<BackupBorrower>(this as BackupBorrower, _$identity);

  /// Serializes this BackupBorrower to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupBorrower;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupBorrower&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.displayId, _this.displayId) || other.displayId == _this.displayId)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.phone, _this.phone) || other.phone == _this.phone)&&(identical(other.address, _this.address) || other.address == _this.address)&&(identical(other.photoFile, _this.photoFile) || other.photoFile == _this.photoFile)&&const DeepCollectionEquality().equals(other.createdAt, _this.createdAt)&&const DeepCollectionEquality().equals(other.updatedAt, _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupBorrower;
  return Object.hash(runtimeType,_this.id,_this.displayId,_this.name,_this.phone,_this.address,_this.photoFile,const DeepCollectionEquality().hash(_this.createdAt),const DeepCollectionEquality().hash(_this.updatedAt));
}

@override
String toString() {
  final _this = this as BackupBorrower;
  return 'BackupBorrower(id: ${_this.id}, displayId: ${_this.displayId}, name: ${_this.name}, phone: ${_this.phone}, address: ${_this.address}, photoFile: ${_this.photoFile}, createdAt: ${_this.createdAt}, updatedAt: ${_this.updatedAt})';
}


}

/// @nodoc
abstract mixin class $BackupBorrowerCopyWith<$Res>  {
  factory $BackupBorrowerCopyWith(BackupBorrower value, $Res Function(BackupBorrower) _then) = _$BackupBorrowerCopyWithImpl;
@useResult
$Res call({
 String? id, String displayId, String name, String? phone, String address, String? photoFile, Object? createdAt, Object? updatedAt
});




}
/// @nodoc
class _$BackupBorrowerCopyWithImpl<$Res>
    implements $BackupBorrowerCopyWith<$Res> {
  _$BackupBorrowerCopyWithImpl(this._self, this._then);

  final BackupBorrower _self;
  final $Res Function(BackupBorrower) _then;

/// Create a copy of BackupBorrower
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? displayId = null,Object? name = null,Object? phone = freezed,Object? address = null,Object? photoFile = freezed,Object? createdAt = freezed,Object? updatedAt = freezed,}) {
  return _then(BackupBorrower(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,displayId: null == displayId ? _self.displayId : displayId // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String,photoFile: freezed == photoFile ? _self.photoFile : photoFile // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt ,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt ,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupBorrower].
extension BackupBorrowerPatterns on BackupBorrower {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupBorrower value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupBorrower() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupBorrower value)  $default,){
final _that = this;
switch (_that) {
case _BackupBorrower():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupBorrower value)?  $default,){
final _that = this;
switch (_that) {
case _BackupBorrower() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id,  String displayId,  String name,  String? phone,  String address,  String? photoFile,  Object? createdAt,  Object? updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupBorrower() when $default != null:
return $default(_that.id,_that.displayId,_that.name,_that.phone,_that.address,_that.photoFile,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id,  String displayId,  String name,  String? phone,  String address,  String? photoFile,  Object? createdAt,  Object? updatedAt)  $default,) {final _that = this;
switch (_that) {
case _BackupBorrower():
return $default(_that.id,_that.displayId,_that.name,_that.phone,_that.address,_that.photoFile,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id,  String displayId,  String name,  String? phone,  String address,  String? photoFile,  Object? createdAt,  Object? updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _BackupBorrower() when $default != null:
return $default(_that.id,_that.displayId,_that.name,_that.phone,_that.address,_that.photoFile,_that.createdAt,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupBorrower implements BackupBorrower {
  const _BackupBorrower({this.id, this.displayId = '', required this.name, this.phone, this.address = '', this.photoFile, this.createdAt, this.updatedAt});
  factory _BackupBorrower.fromJson(Map<String, dynamic> json) => _$BackupBorrowerFromJson(json);

@override final  String? id;
@override@JsonKey() final  String displayId;
@override final  String name;
@override final  String? phone;
@override@JsonKey() final  String address;
@override final  String? photoFile;
@override final  Object? createdAt;
@override final  Object? updatedAt;

/// Create a copy of BackupBorrower
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupBorrowerCopyWith<_BackupBorrower> get copyWith => __$BackupBorrowerCopyWithImpl<_BackupBorrower>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupBorrowerToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupBorrower&&(identical(other.id, id) || other.id == id)&&(identical(other.displayId, displayId) || other.displayId == displayId)&&(identical(other.name, name) || other.name == name)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.address, address) || other.address == address)&&(identical(other.photoFile, photoFile) || other.photoFile == photoFile)&&const DeepCollectionEquality().equals(other.createdAt, createdAt)&&const DeepCollectionEquality().equals(other.updatedAt, updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,displayId,name,phone,address,photoFile,const DeepCollectionEquality().hash(createdAt),const DeepCollectionEquality().hash(updatedAt));
}

@override
String toString() {
    return 'BackupBorrower(id: $id, displayId: $displayId, name: $name, phone: $phone, address: $address, photoFile: $photoFile, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$BackupBorrowerCopyWith<$Res> implements $BackupBorrowerCopyWith<$Res> {
  factory _$BackupBorrowerCopyWith(_BackupBorrower value, $Res Function(_BackupBorrower) _then) = __$BackupBorrowerCopyWithImpl;
@override @useResult
$Res call({
 String? id, String displayId, String name, String? phone, String address, String? photoFile, Object? createdAt, Object? updatedAt
});




}
/// @nodoc
class __$BackupBorrowerCopyWithImpl<$Res>
    implements _$BackupBorrowerCopyWith<$Res> {
  __$BackupBorrowerCopyWithImpl(this._self, this._then);

  final _BackupBorrower _self;
  final $Res Function(_BackupBorrower) _then;

/// Create a copy of BackupBorrower
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? displayId = null,Object? name = null,Object? phone = freezed,Object? address = null,Object? photoFile = freezed,Object? createdAt = freezed,Object? updatedAt = freezed,}) {
  return _then(_BackupBorrower(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,displayId: null == displayId ? _self.displayId : displayId // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String,photoFile: freezed == photoFile ? _self.photoFile : photoFile // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt ,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt ,
  ));
}


}


/// @nodoc
mixin _$BackupLender {

 String? get id; String get displayId; String get lenderType; String get name; String? get phone; String? get institutionDetails; Object? get createdAt; Object? get updatedAt;
/// Create a copy of BackupLender
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupLenderCopyWith<BackupLender> get copyWith => _$BackupLenderCopyWithImpl<BackupLender>(this as BackupLender, _$identity);

  /// Serializes this BackupLender to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupLender;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupLender&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.displayId, _this.displayId) || other.displayId == _this.displayId)&&(identical(other.lenderType, _this.lenderType) || other.lenderType == _this.lenderType)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.phone, _this.phone) || other.phone == _this.phone)&&(identical(other.institutionDetails, _this.institutionDetails) || other.institutionDetails == _this.institutionDetails)&&const DeepCollectionEquality().equals(other.createdAt, _this.createdAt)&&const DeepCollectionEquality().equals(other.updatedAt, _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupLender;
  return Object.hash(runtimeType,_this.id,_this.displayId,_this.lenderType,_this.name,_this.phone,_this.institutionDetails,const DeepCollectionEquality().hash(_this.createdAt),const DeepCollectionEquality().hash(_this.updatedAt));
}

@override
String toString() {
  final _this = this as BackupLender;
  return 'BackupLender(id: ${_this.id}, displayId: ${_this.displayId}, lenderType: ${_this.lenderType}, name: ${_this.name}, phone: ${_this.phone}, institutionDetails: ${_this.institutionDetails}, createdAt: ${_this.createdAt}, updatedAt: ${_this.updatedAt})';
}


}

/// @nodoc
abstract mixin class $BackupLenderCopyWith<$Res>  {
  factory $BackupLenderCopyWith(BackupLender value, $Res Function(BackupLender) _then) = _$BackupLenderCopyWithImpl;
@useResult
$Res call({
 String? id, String displayId, String lenderType, String name, String? phone, String? institutionDetails, Object? createdAt, Object? updatedAt
});




}
/// @nodoc
class _$BackupLenderCopyWithImpl<$Res>
    implements $BackupLenderCopyWith<$Res> {
  _$BackupLenderCopyWithImpl(this._self, this._then);

  final BackupLender _self;
  final $Res Function(BackupLender) _then;

/// Create a copy of BackupLender
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? displayId = null,Object? lenderType = null,Object? name = null,Object? phone = freezed,Object? institutionDetails = freezed,Object? createdAt = freezed,Object? updatedAt = freezed,}) {
  return _then(BackupLender(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,displayId: null == displayId ? _self.displayId : displayId // ignore: cast_nullable_to_non_nullable
as String,lenderType: null == lenderType ? _self.lenderType : lenderType // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,institutionDetails: freezed == institutionDetails ? _self.institutionDetails : institutionDetails // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt ,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt ,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupLender].
extension BackupLenderPatterns on BackupLender {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupLender value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupLender() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupLender value)  $default,){
final _that = this;
switch (_that) {
case _BackupLender():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupLender value)?  $default,){
final _that = this;
switch (_that) {
case _BackupLender() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id,  String displayId,  String lenderType,  String name,  String? phone,  String? institutionDetails,  Object? createdAt,  Object? updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupLender() when $default != null:
return $default(_that.id,_that.displayId,_that.lenderType,_that.name,_that.phone,_that.institutionDetails,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id,  String displayId,  String lenderType,  String name,  String? phone,  String? institutionDetails,  Object? createdAt,  Object? updatedAt)  $default,) {final _that = this;
switch (_that) {
case _BackupLender():
return $default(_that.id,_that.displayId,_that.lenderType,_that.name,_that.phone,_that.institutionDetails,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id,  String displayId,  String lenderType,  String name,  String? phone,  String? institutionDetails,  Object? createdAt,  Object? updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _BackupLender() when $default != null:
return $default(_that.id,_that.displayId,_that.lenderType,_that.name,_that.phone,_that.institutionDetails,_that.createdAt,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupLender implements BackupLender {
  const _BackupLender({this.id, this.displayId = '', this.lenderType = 'individual', required this.name, this.phone, this.institutionDetails, this.createdAt, this.updatedAt});
  factory _BackupLender.fromJson(Map<String, dynamic> json) => _$BackupLenderFromJson(json);

@override final  String? id;
@override@JsonKey() final  String displayId;
@override@JsonKey() final  String lenderType;
@override final  String name;
@override final  String? phone;
@override final  String? institutionDetails;
@override final  Object? createdAt;
@override final  Object? updatedAt;

/// Create a copy of BackupLender
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupLenderCopyWith<_BackupLender> get copyWith => __$BackupLenderCopyWithImpl<_BackupLender>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupLenderToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupLender&&(identical(other.id, id) || other.id == id)&&(identical(other.displayId, displayId) || other.displayId == displayId)&&(identical(other.lenderType, lenderType) || other.lenderType == lenderType)&&(identical(other.name, name) || other.name == name)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.institutionDetails, institutionDetails) || other.institutionDetails == institutionDetails)&&const DeepCollectionEquality().equals(other.createdAt, createdAt)&&const DeepCollectionEquality().equals(other.updatedAt, updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,displayId,lenderType,name,phone,institutionDetails,const DeepCollectionEquality().hash(createdAt),const DeepCollectionEquality().hash(updatedAt));
}

@override
String toString() {
    return 'BackupLender(id: $id, displayId: $displayId, lenderType: $lenderType, name: $name, phone: $phone, institutionDetails: $institutionDetails, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$BackupLenderCopyWith<$Res> implements $BackupLenderCopyWith<$Res> {
  factory _$BackupLenderCopyWith(_BackupLender value, $Res Function(_BackupLender) _then) = __$BackupLenderCopyWithImpl;
@override @useResult
$Res call({
 String? id, String displayId, String lenderType, String name, String? phone, String? institutionDetails, Object? createdAt, Object? updatedAt
});




}
/// @nodoc
class __$BackupLenderCopyWithImpl<$Res>
    implements _$BackupLenderCopyWith<$Res> {
  __$BackupLenderCopyWithImpl(this._self, this._then);

  final _BackupLender _self;
  final $Res Function(_BackupLender) _then;

/// Create a copy of BackupLender
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? displayId = null,Object? lenderType = null,Object? name = null,Object? phone = freezed,Object? institutionDetails = freezed,Object? createdAt = freezed,Object? updatedAt = freezed,}) {
  return _then(_BackupLender(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,displayId: null == displayId ? _self.displayId : displayId // ignore: cast_nullable_to_non_nullable
as String,lenderType: null == lenderType ? _self.lenderType : lenderType // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,institutionDetails: freezed == institutionDetails ? _self.institutionDetails : institutionDetails // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt ,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt ,
  ));
}


}


/// @nodoc
mixin _$BackupItemImage {

 String? get id; String? get itemId; String get file; Object? get createdAt; int get sortOrder;
/// Create a copy of BackupItemImage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupItemImageCopyWith<BackupItemImage> get copyWith => _$BackupItemImageCopyWithImpl<BackupItemImage>(this as BackupItemImage, _$identity);

  /// Serializes this BackupItemImage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupItemImage;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupItemImage&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.itemId, _this.itemId) || other.itemId == _this.itemId)&&(identical(other.file, _this.file) || other.file == _this.file)&&const DeepCollectionEquality().equals(other.createdAt, _this.createdAt)&&(identical(other.sortOrder, _this.sortOrder) || other.sortOrder == _this.sortOrder));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupItemImage;
  return Object.hash(runtimeType,_this.id,_this.itemId,_this.file,const DeepCollectionEquality().hash(_this.createdAt),_this.sortOrder);
}

@override
String toString() {
  final _this = this as BackupItemImage;
  return 'BackupItemImage(id: ${_this.id}, itemId: ${_this.itemId}, file: ${_this.file}, createdAt: ${_this.createdAt}, sortOrder: ${_this.sortOrder})';
}


}

/// @nodoc
abstract mixin class $BackupItemImageCopyWith<$Res>  {
  factory $BackupItemImageCopyWith(BackupItemImage value, $Res Function(BackupItemImage) _then) = _$BackupItemImageCopyWithImpl;
@useResult
$Res call({
 String? id, String? itemId, String file, Object? createdAt, int sortOrder
});




}
/// @nodoc
class _$BackupItemImageCopyWithImpl<$Res>
    implements $BackupItemImageCopyWith<$Res> {
  _$BackupItemImageCopyWithImpl(this._self, this._then);

  final BackupItemImage _self;
  final $Res Function(BackupItemImage) _then;

/// Create a copy of BackupItemImage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? itemId = freezed,Object? file = null,Object? createdAt = freezed,Object? sortOrder = null,}) {
  return _then(BackupItemImage(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,itemId: freezed == itemId ? _self.itemId : itemId // ignore: cast_nullable_to_non_nullable
as String?,file: null == file ? _self.file : file // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt ,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupItemImage].
extension BackupItemImagePatterns on BackupItemImage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupItemImage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupItemImage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupItemImage value)  $default,){
final _that = this;
switch (_that) {
case _BackupItemImage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupItemImage value)?  $default,){
final _that = this;
switch (_that) {
case _BackupItemImage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id,  String? itemId,  String file,  Object? createdAt,  int sortOrder)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupItemImage() when $default != null:
return $default(_that.id,_that.itemId,_that.file,_that.createdAt,_that.sortOrder);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id,  String? itemId,  String file,  Object? createdAt,  int sortOrder)  $default,) {final _that = this;
switch (_that) {
case _BackupItemImage():
return $default(_that.id,_that.itemId,_that.file,_that.createdAt,_that.sortOrder);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id,  String? itemId,  String file,  Object? createdAt,  int sortOrder)?  $default,) {final _that = this;
switch (_that) {
case _BackupItemImage() when $default != null:
return $default(_that.id,_that.itemId,_that.file,_that.createdAt,_that.sortOrder);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupItemImage implements BackupItemImage {
  const _BackupItemImage({this.id, this.itemId, required this.file, this.createdAt, this.sortOrder = 0});
  factory _BackupItemImage.fromJson(Map<String, dynamic> json) => _$BackupItemImageFromJson(json);

@override final  String? id;
@override final  String? itemId;
@override final  String file;
@override final  Object? createdAt;
@override@JsonKey() final  int sortOrder;

/// Create a copy of BackupItemImage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupItemImageCopyWith<_BackupItemImage> get copyWith => __$BackupItemImageCopyWithImpl<_BackupItemImage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupItemImageToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupItemImage&&(identical(other.id, id) || other.id == id)&&(identical(other.itemId, itemId) || other.itemId == itemId)&&(identical(other.file, file) || other.file == file)&&const DeepCollectionEquality().equals(other.createdAt, createdAt)&&(identical(other.sortOrder, sortOrder) || other.sortOrder == sortOrder));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,itemId,file,const DeepCollectionEquality().hash(createdAt),sortOrder);
}

@override
String toString() {
    return 'BackupItemImage(id: $id, itemId: $itemId, file: $file, createdAt: $createdAt, sortOrder: $sortOrder)';
}


}

/// @nodoc
abstract mixin class _$BackupItemImageCopyWith<$Res> implements $BackupItemImageCopyWith<$Res> {
  factory _$BackupItemImageCopyWith(_BackupItemImage value, $Res Function(_BackupItemImage) _then) = __$BackupItemImageCopyWithImpl;
@override @useResult
$Res call({
 String? id, String? itemId, String file, Object? createdAt, int sortOrder
});




}
/// @nodoc
class __$BackupItemImageCopyWithImpl<$Res>
    implements _$BackupItemImageCopyWith<$Res> {
  __$BackupItemImageCopyWithImpl(this._self, this._then);

  final _BackupItemImage _self;
  final $Res Function(_BackupItemImage) _then;

/// Create a copy of BackupItemImage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? itemId = freezed,Object? file = null,Object? createdAt = freezed,Object? sortOrder = null,}) {
  return _then(_BackupItemImage(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,itemId: freezed == itemId ? _self.itemId : itemId // ignore: cast_nullable_to_non_nullable
as String?,file: null == file ? _self.file : file // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt ,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$BackupItem {

 String? get id; String? get recordId; String get name; String get itemCategory; String? get description; num get weight; num get purity; num get rate; num get itemValue; num get lendPercentage; num get lendableAmount; String? get sourceItemId; int? get sortOrder; List<BackupItemImage> get images;
/// Create a copy of BackupItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupItemCopyWith<BackupItem> get copyWith => _$BackupItemCopyWithImpl<BackupItem>(this as BackupItem, _$identity);

  /// Serializes this BackupItem to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupItem;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupItem&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.recordId, _this.recordId) || other.recordId == _this.recordId)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.itemCategory, _this.itemCategory) || other.itemCategory == _this.itemCategory)&&(identical(other.description, _this.description) || other.description == _this.description)&&(identical(other.weight, _this.weight) || other.weight == _this.weight)&&(identical(other.purity, _this.purity) || other.purity == _this.purity)&&(identical(other.rate, _this.rate) || other.rate == _this.rate)&&(identical(other.itemValue, _this.itemValue) || other.itemValue == _this.itemValue)&&(identical(other.lendPercentage, _this.lendPercentage) || other.lendPercentage == _this.lendPercentage)&&(identical(other.lendableAmount, _this.lendableAmount) || other.lendableAmount == _this.lendableAmount)&&(identical(other.sourceItemId, _this.sourceItemId) || other.sourceItemId == _this.sourceItemId)&&(identical(other.sortOrder, _this.sortOrder) || other.sortOrder == _this.sortOrder)&&const DeepCollectionEquality().equals(other.images, _this.images));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupItem;
  return Object.hash(runtimeType,_this.id,_this.recordId,_this.name,_this.itemCategory,_this.description,_this.weight,_this.purity,_this.rate,_this.itemValue,_this.lendPercentage,_this.lendableAmount,_this.sourceItemId,_this.sortOrder,const DeepCollectionEquality().hash(_this.images));
}

@override
String toString() {
  final _this = this as BackupItem;
  return 'BackupItem(id: ${_this.id}, recordId: ${_this.recordId}, name: ${_this.name}, itemCategory: ${_this.itemCategory}, description: ${_this.description}, weight: ${_this.weight}, purity: ${_this.purity}, rate: ${_this.rate}, itemValue: ${_this.itemValue}, lendPercentage: ${_this.lendPercentage}, lendableAmount: ${_this.lendableAmount}, sourceItemId: ${_this.sourceItemId}, sortOrder: ${_this.sortOrder}, images: ${_this.images})';
}


}

/// @nodoc
abstract mixin class $BackupItemCopyWith<$Res>  {
  factory $BackupItemCopyWith(BackupItem value, $Res Function(BackupItem) _then) = _$BackupItemCopyWithImpl;
@useResult
$Res call({
 String? id, String? recordId, String name, String itemCategory, String? description, num weight, num purity, num rate, num itemValue, num lendPercentage, num lendableAmount, String? sourceItemId, int? sortOrder, List<BackupItemImage> images
});




}
/// @nodoc
class _$BackupItemCopyWithImpl<$Res>
    implements $BackupItemCopyWith<$Res> {
  _$BackupItemCopyWithImpl(this._self, this._then);

  final BackupItem _self;
  final $Res Function(BackupItem) _then;

/// Create a copy of BackupItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? recordId = freezed,Object? name = null,Object? itemCategory = null,Object? description = freezed,Object? weight = null,Object? purity = null,Object? rate = null,Object? itemValue = null,Object? lendPercentage = null,Object? lendableAmount = null,Object? sourceItemId = freezed,Object? sortOrder = freezed,Object? images = null,}) {
  return _then(BackupItem(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,recordId: freezed == recordId ? _self.recordId : recordId // ignore: cast_nullable_to_non_nullable
as String?,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,itemCategory: null == itemCategory ? _self.itemCategory : itemCategory // ignore: cast_nullable_to_non_nullable
as String,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,weight: null == weight ? _self.weight : weight // ignore: cast_nullable_to_non_nullable
as num,purity: null == purity ? _self.purity : purity // ignore: cast_nullable_to_non_nullable
as num,rate: null == rate ? _self.rate : rate // ignore: cast_nullable_to_non_nullable
as num,itemValue: null == itemValue ? _self.itemValue : itemValue // ignore: cast_nullable_to_non_nullable
as num,lendPercentage: null == lendPercentage ? _self.lendPercentage : lendPercentage // ignore: cast_nullable_to_non_nullable
as num,lendableAmount: null == lendableAmount ? _self.lendableAmount : lendableAmount // ignore: cast_nullable_to_non_nullable
as num,sourceItemId: freezed == sourceItemId ? _self.sourceItemId : sourceItemId // ignore: cast_nullable_to_non_nullable
as String?,sortOrder: freezed == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int?,images: null == images ? _self.images : images // ignore: cast_nullable_to_non_nullable
as List<BackupItemImage>,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupItem].
extension BackupItemPatterns on BackupItem {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupItem() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupItem value)  $default,){
final _that = this;
switch (_that) {
case _BackupItem():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupItem value)?  $default,){
final _that = this;
switch (_that) {
case _BackupItem() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id,  String? recordId,  String name,  String itemCategory,  String? description,  num weight,  num purity,  num rate,  num itemValue,  num lendPercentage,  num lendableAmount,  String? sourceItemId,  int? sortOrder,  List<BackupItemImage> images)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupItem() when $default != null:
return $default(_that.id,_that.recordId,_that.name,_that.itemCategory,_that.description,_that.weight,_that.purity,_that.rate,_that.itemValue,_that.lendPercentage,_that.lendableAmount,_that.sourceItemId,_that.sortOrder,_that.images);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id,  String? recordId,  String name,  String itemCategory,  String? description,  num weight,  num purity,  num rate,  num itemValue,  num lendPercentage,  num lendableAmount,  String? sourceItemId,  int? sortOrder,  List<BackupItemImage> images)  $default,) {final _that = this;
switch (_that) {
case _BackupItem():
return $default(_that.id,_that.recordId,_that.name,_that.itemCategory,_that.description,_that.weight,_that.purity,_that.rate,_that.itemValue,_that.lendPercentage,_that.lendableAmount,_that.sourceItemId,_that.sortOrder,_that.images);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id,  String? recordId,  String name,  String itemCategory,  String? description,  num weight,  num purity,  num rate,  num itemValue,  num lendPercentage,  num lendableAmount,  String? sourceItemId,  int? sortOrder,  List<BackupItemImage> images)?  $default,) {final _that = this;
switch (_that) {
case _BackupItem() when $default != null:
return $default(_that.id,_that.recordId,_that.name,_that.itemCategory,_that.description,_that.weight,_that.purity,_that.rate,_that.itemValue,_that.lendPercentage,_that.lendableAmount,_that.sourceItemId,_that.sortOrder,_that.images);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupItem implements BackupItem {
  const _BackupItem({this.id, this.recordId, this.name = '', this.itemCategory = 'Unknown', this.description, this.weight = 0, this.purity = 0, this.rate = 0, this.itemValue = 0, this.lendPercentage = 0, this.lendableAmount = 0, this.sourceItemId, this.sortOrder,  List<BackupItemImage> images = const <BackupItemImage>[]}): _images = images;
  factory _BackupItem.fromJson(Map<String, dynamic> json) => _$BackupItemFromJson(json);

@override final  String? id;
@override final  String? recordId;
@override@JsonKey() final  String name;
@override@JsonKey() final  String itemCategory;
@override final  String? description;
@override@JsonKey() final  num weight;
@override@JsonKey() final  num purity;
@override@JsonKey() final  num rate;
@override@JsonKey() final  num itemValue;
@override@JsonKey() final  num lendPercentage;
@override@JsonKey() final  num lendableAmount;
@override final  String? sourceItemId;
@override final  int? sortOrder;
 final  List<BackupItemImage> _images;
@override@JsonKey() List<BackupItemImage> get images {
  if (_images is EqualUnmodifiableListView) return _images;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_images);
}


/// Create a copy of BackupItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupItemCopyWith<_BackupItem> get copyWith => __$BackupItemCopyWithImpl<_BackupItem>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupItemToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupItem&&(identical(other.id, id) || other.id == id)&&(identical(other.recordId, recordId) || other.recordId == recordId)&&(identical(other.name, name) || other.name == name)&&(identical(other.itemCategory, itemCategory) || other.itemCategory == itemCategory)&&(identical(other.description, description) || other.description == description)&&(identical(other.weight, weight) || other.weight == weight)&&(identical(other.purity, purity) || other.purity == purity)&&(identical(other.rate, rate) || other.rate == rate)&&(identical(other.itemValue, itemValue) || other.itemValue == itemValue)&&(identical(other.lendPercentage, lendPercentage) || other.lendPercentage == lendPercentage)&&(identical(other.lendableAmount, lendableAmount) || other.lendableAmount == lendableAmount)&&(identical(other.sourceItemId, sourceItemId) || other.sourceItemId == sourceItemId)&&(identical(other.sortOrder, sortOrder) || other.sortOrder == sortOrder)&&const DeepCollectionEquality().equals(other.images, _images));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,recordId,name,itemCategory,description,weight,purity,rate,itemValue,lendPercentage,lendableAmount,sourceItemId,sortOrder,const DeepCollectionEquality().hash(_images));
}

@override
String toString() {
    return 'BackupItem(id: $id, recordId: $recordId, name: $name, itemCategory: $itemCategory, description: $description, weight: $weight, purity: $purity, rate: $rate, itemValue: $itemValue, lendPercentage: $lendPercentage, lendableAmount: $lendableAmount, sourceItemId: $sourceItemId, sortOrder: $sortOrder, images: $images)';
}


}

/// @nodoc
abstract mixin class _$BackupItemCopyWith<$Res> implements $BackupItemCopyWith<$Res> {
  factory _$BackupItemCopyWith(_BackupItem value, $Res Function(_BackupItem) _then) = __$BackupItemCopyWithImpl;
@override @useResult
$Res call({
 String? id, String? recordId, String name, String itemCategory, String? description, num weight, num purity, num rate, num itemValue, num lendPercentage, num lendableAmount, String? sourceItemId, int? sortOrder, List<BackupItemImage> images
});




}
/// @nodoc
class __$BackupItemCopyWithImpl<$Res>
    implements _$BackupItemCopyWith<$Res> {
  __$BackupItemCopyWithImpl(this._self, this._then);

  final _BackupItem _self;
  final $Res Function(_BackupItem) _then;

/// Create a copy of BackupItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? recordId = freezed,Object? name = null,Object? itemCategory = null,Object? description = freezed,Object? weight = null,Object? purity = null,Object? rate = null,Object? itemValue = null,Object? lendPercentage = null,Object? lendableAmount = null,Object? sourceItemId = freezed,Object? sortOrder = freezed,Object? images = null,}) {
  return _then(_BackupItem(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,recordId: freezed == recordId ? _self.recordId : recordId // ignore: cast_nullable_to_non_nullable
as String?,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,itemCategory: null == itemCategory ? _self.itemCategory : itemCategory // ignore: cast_nullable_to_non_nullable
as String,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,weight: null == weight ? _self.weight : weight // ignore: cast_nullable_to_non_nullable
as num,purity: null == purity ? _self.purity : purity // ignore: cast_nullable_to_non_nullable
as num,rate: null == rate ? _self.rate : rate // ignore: cast_nullable_to_non_nullable
as num,itemValue: null == itemValue ? _self.itemValue : itemValue // ignore: cast_nullable_to_non_nullable
as num,lendPercentage: null == lendPercentage ? _self.lendPercentage : lendPercentage // ignore: cast_nullable_to_non_nullable
as num,lendableAmount: null == lendableAmount ? _self.lendableAmount : lendableAmount // ignore: cast_nullable_to_non_nullable
as num,sourceItemId: freezed == sourceItemId ? _self.sourceItemId : sourceItemId // ignore: cast_nullable_to_non_nullable
as String?,sortOrder: freezed == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int?,images: null == images ? _self._images : images // ignore: cast_nullable_to_non_nullable
as List<BackupItemImage>,
  ));
}


}


/// @nodoc
mixin _$BackupPayment {

 String? get id; String? get recordId; num get amount; String get date; String? get notes; num get interestPaid; num get principalPaid; String get paymentId;
/// Create a copy of BackupPayment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupPaymentCopyWith<BackupPayment> get copyWith => _$BackupPaymentCopyWithImpl<BackupPayment>(this as BackupPayment, _$identity);

  /// Serializes this BackupPayment to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupPayment;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupPayment&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.recordId, _this.recordId) || other.recordId == _this.recordId)&&(identical(other.amount, _this.amount) || other.amount == _this.amount)&&(identical(other.date, _this.date) || other.date == _this.date)&&(identical(other.notes, _this.notes) || other.notes == _this.notes)&&(identical(other.interestPaid, _this.interestPaid) || other.interestPaid == _this.interestPaid)&&(identical(other.principalPaid, _this.principalPaid) || other.principalPaid == _this.principalPaid)&&(identical(other.paymentId, _this.paymentId) || other.paymentId == _this.paymentId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupPayment;
  return Object.hash(runtimeType,_this.id,_this.recordId,_this.amount,_this.date,_this.notes,_this.interestPaid,_this.principalPaid,_this.paymentId);
}

@override
String toString() {
  final _this = this as BackupPayment;
  return 'BackupPayment(id: ${_this.id}, recordId: ${_this.recordId}, amount: ${_this.amount}, date: ${_this.date}, notes: ${_this.notes}, interestPaid: ${_this.interestPaid}, principalPaid: ${_this.principalPaid}, paymentId: ${_this.paymentId})';
}


}

/// @nodoc
abstract mixin class $BackupPaymentCopyWith<$Res>  {
  factory $BackupPaymentCopyWith(BackupPayment value, $Res Function(BackupPayment) _then) = _$BackupPaymentCopyWithImpl;
@useResult
$Res call({
 String? id, String? recordId, num amount, String date, String? notes, num interestPaid, num principalPaid, String paymentId
});




}
/// @nodoc
class _$BackupPaymentCopyWithImpl<$Res>
    implements $BackupPaymentCopyWith<$Res> {
  _$BackupPaymentCopyWithImpl(this._self, this._then);

  final BackupPayment _self;
  final $Res Function(BackupPayment) _then;

/// Create a copy of BackupPayment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? recordId = freezed,Object? amount = null,Object? date = null,Object? notes = freezed,Object? interestPaid = null,Object? principalPaid = null,Object? paymentId = null,}) {
  return _then(BackupPayment(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,recordId: freezed == recordId ? _self.recordId : recordId // ignore: cast_nullable_to_non_nullable
as String?,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as num,date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,notes: freezed == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as String?,interestPaid: null == interestPaid ? _self.interestPaid : interestPaid // ignore: cast_nullable_to_non_nullable
as num,principalPaid: null == principalPaid ? _self.principalPaid : principalPaid // ignore: cast_nullable_to_non_nullable
as num,paymentId: null == paymentId ? _self.paymentId : paymentId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupPayment].
extension BackupPaymentPatterns on BackupPayment {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupPayment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupPayment() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupPayment value)  $default,){
final _that = this;
switch (_that) {
case _BackupPayment():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupPayment value)?  $default,){
final _that = this;
switch (_that) {
case _BackupPayment() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id,  String? recordId,  num amount,  String date,  String? notes,  num interestPaid,  num principalPaid,  String paymentId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupPayment() when $default != null:
return $default(_that.id,_that.recordId,_that.amount,_that.date,_that.notes,_that.interestPaid,_that.principalPaid,_that.paymentId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id,  String? recordId,  num amount,  String date,  String? notes,  num interestPaid,  num principalPaid,  String paymentId)  $default,) {final _that = this;
switch (_that) {
case _BackupPayment():
return $default(_that.id,_that.recordId,_that.amount,_that.date,_that.notes,_that.interestPaid,_that.principalPaid,_that.paymentId);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id,  String? recordId,  num amount,  String date,  String? notes,  num interestPaid,  num principalPaid,  String paymentId)?  $default,) {final _that = this;
switch (_that) {
case _BackupPayment() when $default != null:
return $default(_that.id,_that.recordId,_that.amount,_that.date,_that.notes,_that.interestPaid,_that.principalPaid,_that.paymentId);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupPayment implements BackupPayment {
  const _BackupPayment({this.id, this.recordId, required this.amount, required this.date, this.notes, this.interestPaid = 0, this.principalPaid = 0, this.paymentId = ''});
  factory _BackupPayment.fromJson(Map<String, dynamic> json) => _$BackupPaymentFromJson(json);

@override final  String? id;
@override final  String? recordId;
@override final  num amount;
@override final  String date;
@override final  String? notes;
@override@JsonKey() final  num interestPaid;
@override@JsonKey() final  num principalPaid;
@override@JsonKey() final  String paymentId;

/// Create a copy of BackupPayment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupPaymentCopyWith<_BackupPayment> get copyWith => __$BackupPaymentCopyWithImpl<_BackupPayment>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupPaymentToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupPayment&&(identical(other.id, id) || other.id == id)&&(identical(other.recordId, recordId) || other.recordId == recordId)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.date, date) || other.date == date)&&(identical(other.notes, notes) || other.notes == notes)&&(identical(other.interestPaid, interestPaid) || other.interestPaid == interestPaid)&&(identical(other.principalPaid, principalPaid) || other.principalPaid == principalPaid)&&(identical(other.paymentId, paymentId) || other.paymentId == paymentId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,recordId,amount,date,notes,interestPaid,principalPaid,paymentId);
}

@override
String toString() {
    return 'BackupPayment(id: $id, recordId: $recordId, amount: $amount, date: $date, notes: $notes, interestPaid: $interestPaid, principalPaid: $principalPaid, paymentId: $paymentId)';
}


}

/// @nodoc
abstract mixin class _$BackupPaymentCopyWith<$Res> implements $BackupPaymentCopyWith<$Res> {
  factory _$BackupPaymentCopyWith(_BackupPayment value, $Res Function(_BackupPayment) _then) = __$BackupPaymentCopyWithImpl;
@override @useResult
$Res call({
 String? id, String? recordId, num amount, String date, String? notes, num interestPaid, num principalPaid, String paymentId
});




}
/// @nodoc
class __$BackupPaymentCopyWithImpl<$Res>
    implements _$BackupPaymentCopyWith<$Res> {
  __$BackupPaymentCopyWithImpl(this._self, this._then);

  final _BackupPayment _self;
  final $Res Function(_BackupPayment) _then;

/// Create a copy of BackupPayment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? recordId = freezed,Object? amount = null,Object? date = null,Object? notes = freezed,Object? interestPaid = null,Object? principalPaid = null,Object? paymentId = null,}) {
  return _then(_BackupPayment(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,recordId: freezed == recordId ? _self.recordId : recordId // ignore: cast_nullable_to_non_nullable
as String?,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as num,date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,notes: freezed == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as String?,interestPaid: null == interestPaid ? _self.interestPaid : interestPaid // ignore: cast_nullable_to_non_nullable
as num,principalPaid: null == principalPaid ? _self.principalPaid : principalPaid // ignore: cast_nullable_to_non_nullable
as num,paymentId: null == paymentId ? _self.paymentId : paymentId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$BackupAdvance {

 String? get id; String get recordId; String get advanceId; num get amount; String get date; String? get notes; Object? get createdAt;
/// Create a copy of BackupAdvance
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupAdvanceCopyWith<BackupAdvance> get copyWith => _$BackupAdvanceCopyWithImpl<BackupAdvance>(this as BackupAdvance, _$identity);

  /// Serializes this BackupAdvance to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupAdvance;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupAdvance&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.recordId, _this.recordId) || other.recordId == _this.recordId)&&(identical(other.advanceId, _this.advanceId) || other.advanceId == _this.advanceId)&&(identical(other.amount, _this.amount) || other.amount == _this.amount)&&(identical(other.date, _this.date) || other.date == _this.date)&&(identical(other.notes, _this.notes) || other.notes == _this.notes)&&const DeepCollectionEquality().equals(other.createdAt, _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupAdvance;
  return Object.hash(runtimeType,_this.id,_this.recordId,_this.advanceId,_this.amount,_this.date,_this.notes,const DeepCollectionEquality().hash(_this.createdAt));
}

@override
String toString() {
  final _this = this as BackupAdvance;
  return 'BackupAdvance(id: ${_this.id}, recordId: ${_this.recordId}, advanceId: ${_this.advanceId}, amount: ${_this.amount}, date: ${_this.date}, notes: ${_this.notes}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $BackupAdvanceCopyWith<$Res>  {
  factory $BackupAdvanceCopyWith(BackupAdvance value, $Res Function(BackupAdvance) _then) = _$BackupAdvanceCopyWithImpl;
@useResult
$Res call({
 String? id, String recordId, String advanceId, num amount, String date, String? notes, Object? createdAt
});




}
/// @nodoc
class _$BackupAdvanceCopyWithImpl<$Res>
    implements $BackupAdvanceCopyWith<$Res> {
  _$BackupAdvanceCopyWithImpl(this._self, this._then);

  final BackupAdvance _self;
  final $Res Function(BackupAdvance) _then;

/// Create a copy of BackupAdvance
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? recordId = null,Object? advanceId = null,Object? amount = null,Object? date = null,Object? notes = freezed,Object? createdAt = freezed,}) {
  return _then(BackupAdvance(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,recordId: null == recordId ? _self.recordId : recordId // ignore: cast_nullable_to_non_nullable
as String,advanceId: null == advanceId ? _self.advanceId : advanceId // ignore: cast_nullable_to_non_nullable
as String,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as num,date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,notes: freezed == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt ,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupAdvance].
extension BackupAdvancePatterns on BackupAdvance {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupAdvance value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupAdvance() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupAdvance value)  $default,){
final _that = this;
switch (_that) {
case _BackupAdvance():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupAdvance value)?  $default,){
final _that = this;
switch (_that) {
case _BackupAdvance() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id,  String recordId,  String advanceId,  num amount,  String date,  String? notes,  Object? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupAdvance() when $default != null:
return $default(_that.id,_that.recordId,_that.advanceId,_that.amount,_that.date,_that.notes,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id,  String recordId,  String advanceId,  num amount,  String date,  String? notes,  Object? createdAt)  $default,) {final _that = this;
switch (_that) {
case _BackupAdvance():
return $default(_that.id,_that.recordId,_that.advanceId,_that.amount,_that.date,_that.notes,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id,  String recordId,  String advanceId,  num amount,  String date,  String? notes,  Object? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _BackupAdvance() when $default != null:
return $default(_that.id,_that.recordId,_that.advanceId,_that.amount,_that.date,_that.notes,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupAdvance implements BackupAdvance {
  const _BackupAdvance({this.id, required this.recordId, this.advanceId = '', required this.amount, required this.date, this.notes, this.createdAt});
  factory _BackupAdvance.fromJson(Map<String, dynamic> json) => _$BackupAdvanceFromJson(json);

@override final  String? id;
@override final  String recordId;
@override@JsonKey() final  String advanceId;
@override final  num amount;
@override final  String date;
@override final  String? notes;
@override final  Object? createdAt;

/// Create a copy of BackupAdvance
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupAdvanceCopyWith<_BackupAdvance> get copyWith => __$BackupAdvanceCopyWithImpl<_BackupAdvance>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupAdvanceToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupAdvance&&(identical(other.id, id) || other.id == id)&&(identical(other.recordId, recordId) || other.recordId == recordId)&&(identical(other.advanceId, advanceId) || other.advanceId == advanceId)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.date, date) || other.date == date)&&(identical(other.notes, notes) || other.notes == notes)&&const DeepCollectionEquality().equals(other.createdAt, createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,recordId,advanceId,amount,date,notes,const DeepCollectionEquality().hash(createdAt));
}

@override
String toString() {
    return 'BackupAdvance(id: $id, recordId: $recordId, advanceId: $advanceId, amount: $amount, date: $date, notes: $notes, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$BackupAdvanceCopyWith<$Res> implements $BackupAdvanceCopyWith<$Res> {
  factory _$BackupAdvanceCopyWith(_BackupAdvance value, $Res Function(_BackupAdvance) _then) = __$BackupAdvanceCopyWithImpl;
@override @useResult
$Res call({
 String? id, String recordId, String advanceId, num amount, String date, String? notes, Object? createdAt
});




}
/// @nodoc
class __$BackupAdvanceCopyWithImpl<$Res>
    implements _$BackupAdvanceCopyWith<$Res> {
  __$BackupAdvanceCopyWithImpl(this._self, this._then);

  final _BackupAdvance _self;
  final $Res Function(_BackupAdvance) _then;

/// Create a copy of BackupAdvance
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? recordId = null,Object? advanceId = null,Object? amount = null,Object? date = null,Object? notes = freezed,Object? createdAt = freezed,}) {
  return _then(_BackupAdvance(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,recordId: null == recordId ? _self.recordId : recordId // ignore: cast_nullable_to_non_nullable
as String,advanceId: null == advanceId ? _self.advanceId : advanceId // ignore: cast_nullable_to_non_nullable
as String,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as num,date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,notes: freezed == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt ,
  ));
}


}


/// @nodoc
mixin _$BackupRecord {

 String? get id; String get transactionId; String get type; String? get borrowerId; String? get lenderId; String? get customerId; String? get customerName; String get startDate; num get principalAmount; num get interestRate; String? get endDate; String get status; String? get settledDate; num? get calculatedInterest; String? get linkedRecordId; String get itemCategory; Object? get createdAt; Object? get updatedAt; List<BackupItem> get items; List<BackupPayment> get payments;
/// Create a copy of BackupRecord
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupRecordCopyWith<BackupRecord> get copyWith => _$BackupRecordCopyWithImpl<BackupRecord>(this as BackupRecord, _$identity);

  /// Serializes this BackupRecord to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupRecord;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupRecord&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.transactionId, _this.transactionId) || other.transactionId == _this.transactionId)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.borrowerId, _this.borrowerId) || other.borrowerId == _this.borrowerId)&&(identical(other.lenderId, _this.lenderId) || other.lenderId == _this.lenderId)&&(identical(other.customerId, _this.customerId) || other.customerId == _this.customerId)&&(identical(other.customerName, _this.customerName) || other.customerName == _this.customerName)&&(identical(other.startDate, _this.startDate) || other.startDate == _this.startDate)&&(identical(other.principalAmount, _this.principalAmount) || other.principalAmount == _this.principalAmount)&&(identical(other.interestRate, _this.interestRate) || other.interestRate == _this.interestRate)&&(identical(other.endDate, _this.endDate) || other.endDate == _this.endDate)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.settledDate, _this.settledDate) || other.settledDate == _this.settledDate)&&(identical(other.calculatedInterest, _this.calculatedInterest) || other.calculatedInterest == _this.calculatedInterest)&&(identical(other.linkedRecordId, _this.linkedRecordId) || other.linkedRecordId == _this.linkedRecordId)&&(identical(other.itemCategory, _this.itemCategory) || other.itemCategory == _this.itemCategory)&&const DeepCollectionEquality().equals(other.createdAt, _this.createdAt)&&const DeepCollectionEquality().equals(other.updatedAt, _this.updatedAt)&&const DeepCollectionEquality().equals(other.items, _this.items)&&const DeepCollectionEquality().equals(other.payments, _this.payments));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupRecord;
  return Object.hashAll([runtimeType,_this.id,_this.transactionId,_this.type,_this.borrowerId,_this.lenderId,_this.customerId,_this.customerName,_this.startDate,_this.principalAmount,_this.interestRate,_this.endDate,_this.status,_this.settledDate,_this.calculatedInterest,_this.linkedRecordId,_this.itemCategory,const DeepCollectionEquality().hash(_this.createdAt),const DeepCollectionEquality().hash(_this.updatedAt),const DeepCollectionEquality().hash(_this.items),const DeepCollectionEquality().hash(_this.payments)]);
}

@override
String toString() {
  final _this = this as BackupRecord;
  return 'BackupRecord(id: ${_this.id}, transactionId: ${_this.transactionId}, type: ${_this.type}, borrowerId: ${_this.borrowerId}, lenderId: ${_this.lenderId}, customerId: ${_this.customerId}, customerName: ${_this.customerName}, startDate: ${_this.startDate}, principalAmount: ${_this.principalAmount}, interestRate: ${_this.interestRate}, endDate: ${_this.endDate}, status: ${_this.status}, settledDate: ${_this.settledDate}, calculatedInterest: ${_this.calculatedInterest}, linkedRecordId: ${_this.linkedRecordId}, itemCategory: ${_this.itemCategory}, createdAt: ${_this.createdAt}, updatedAt: ${_this.updatedAt}, items: ${_this.items}, payments: ${_this.payments})';
}


}

/// @nodoc
abstract mixin class $BackupRecordCopyWith<$Res>  {
  factory $BackupRecordCopyWith(BackupRecord value, $Res Function(BackupRecord) _then) = _$BackupRecordCopyWithImpl;
@useResult
$Res call({
 String? id, String transactionId, String type, String? borrowerId, String? lenderId, String? customerId, String? customerName, String startDate, num principalAmount, num interestRate, String? endDate, String status, String? settledDate, num? calculatedInterest, String? linkedRecordId, String itemCategory, Object? createdAt, Object? updatedAt, List<BackupItem> items, List<BackupPayment> payments
});




}
/// @nodoc
class _$BackupRecordCopyWithImpl<$Res>
    implements $BackupRecordCopyWith<$Res> {
  _$BackupRecordCopyWithImpl(this._self, this._then);

  final BackupRecord _self;
  final $Res Function(BackupRecord) _then;

/// Create a copy of BackupRecord
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? transactionId = null,Object? type = null,Object? borrowerId = freezed,Object? lenderId = freezed,Object? customerId = freezed,Object? customerName = freezed,Object? startDate = null,Object? principalAmount = null,Object? interestRate = null,Object? endDate = freezed,Object? status = null,Object? settledDate = freezed,Object? calculatedInterest = freezed,Object? linkedRecordId = freezed,Object? itemCategory = null,Object? createdAt = freezed,Object? updatedAt = freezed,Object? items = null,Object? payments = null,}) {
  return _then(BackupRecord(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,transactionId: null == transactionId ? _self.transactionId : transactionId // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,borrowerId: freezed == borrowerId ? _self.borrowerId : borrowerId // ignore: cast_nullable_to_non_nullable
as String?,lenderId: freezed == lenderId ? _self.lenderId : lenderId // ignore: cast_nullable_to_non_nullable
as String?,customerId: freezed == customerId ? _self.customerId : customerId // ignore: cast_nullable_to_non_nullable
as String?,customerName: freezed == customerName ? _self.customerName : customerName // ignore: cast_nullable_to_non_nullable
as String?,startDate: null == startDate ? _self.startDate : startDate // ignore: cast_nullable_to_non_nullable
as String,principalAmount: null == principalAmount ? _self.principalAmount : principalAmount // ignore: cast_nullable_to_non_nullable
as num,interestRate: null == interestRate ? _self.interestRate : interestRate // ignore: cast_nullable_to_non_nullable
as num,endDate: freezed == endDate ? _self.endDate : endDate // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,settledDate: freezed == settledDate ? _self.settledDate : settledDate // ignore: cast_nullable_to_non_nullable
as String?,calculatedInterest: freezed == calculatedInterest ? _self.calculatedInterest : calculatedInterest // ignore: cast_nullable_to_non_nullable
as num?,linkedRecordId: freezed == linkedRecordId ? _self.linkedRecordId : linkedRecordId // ignore: cast_nullable_to_non_nullable
as String?,itemCategory: null == itemCategory ? _self.itemCategory : itemCategory // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt ,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt ,items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<BackupItem>,payments: null == payments ? _self.payments : payments // ignore: cast_nullable_to_non_nullable
as List<BackupPayment>,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupRecord].
extension BackupRecordPatterns on BackupRecord {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupRecord value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupRecord() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupRecord value)  $default,){
final _that = this;
switch (_that) {
case _BackupRecord():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupRecord value)?  $default,){
final _that = this;
switch (_that) {
case _BackupRecord() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id,  String transactionId,  String type,  String? borrowerId,  String? lenderId,  String? customerId,  String? customerName,  String startDate,  num principalAmount,  num interestRate,  String? endDate,  String status,  String? settledDate,  num? calculatedInterest,  String? linkedRecordId,  String itemCategory,  Object? createdAt,  Object? updatedAt,  List<BackupItem> items,  List<BackupPayment> payments)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupRecord() when $default != null:
return $default(_that.id,_that.transactionId,_that.type,_that.borrowerId,_that.lenderId,_that.customerId,_that.customerName,_that.startDate,_that.principalAmount,_that.interestRate,_that.endDate,_that.status,_that.settledDate,_that.calculatedInterest,_that.linkedRecordId,_that.itemCategory,_that.createdAt,_that.updatedAt,_that.items,_that.payments);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id,  String transactionId,  String type,  String? borrowerId,  String? lenderId,  String? customerId,  String? customerName,  String startDate,  num principalAmount,  num interestRate,  String? endDate,  String status,  String? settledDate,  num? calculatedInterest,  String? linkedRecordId,  String itemCategory,  Object? createdAt,  Object? updatedAt,  List<BackupItem> items,  List<BackupPayment> payments)  $default,) {final _that = this;
switch (_that) {
case _BackupRecord():
return $default(_that.id,_that.transactionId,_that.type,_that.borrowerId,_that.lenderId,_that.customerId,_that.customerName,_that.startDate,_that.principalAmount,_that.interestRate,_that.endDate,_that.status,_that.settledDate,_that.calculatedInterest,_that.linkedRecordId,_that.itemCategory,_that.createdAt,_that.updatedAt,_that.items,_that.payments);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id,  String transactionId,  String type,  String? borrowerId,  String? lenderId,  String? customerId,  String? customerName,  String startDate,  num principalAmount,  num interestRate,  String? endDate,  String status,  String? settledDate,  num? calculatedInterest,  String? linkedRecordId,  String itemCategory,  Object? createdAt,  Object? updatedAt,  List<BackupItem> items,  List<BackupPayment> payments)?  $default,) {final _that = this;
switch (_that) {
case _BackupRecord() when $default != null:
return $default(_that.id,_that.transactionId,_that.type,_that.borrowerId,_that.lenderId,_that.customerId,_that.customerName,_that.startDate,_that.principalAmount,_that.interestRate,_that.endDate,_that.status,_that.settledDate,_that.calculatedInterest,_that.linkedRecordId,_that.itemCategory,_that.createdAt,_that.updatedAt,_that.items,_that.payments);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupRecord implements BackupRecord {
  const _BackupRecord({this.id, this.transactionId = '', this.type = 'borrower', this.borrowerId, this.lenderId, this.customerId, this.customerName, required this.startDate, required this.principalAmount, required this.interestRate, this.endDate, this.status = 'active', this.settledDate, this.calculatedInterest, this.linkedRecordId, this.itemCategory = 'Unknown', this.createdAt, this.updatedAt,  List<BackupItem> items = const <BackupItem>[],  List<BackupPayment> payments = const <BackupPayment>[]}): _items = items,_payments = payments;
  factory _BackupRecord.fromJson(Map<String, dynamic> json) => _$BackupRecordFromJson(json);

@override final  String? id;
@override@JsonKey() final  String transactionId;
@override@JsonKey() final  String type;
@override final  String? borrowerId;
@override final  String? lenderId;
@override final  String? customerId;
@override final  String? customerName;
@override final  String startDate;
@override final  num principalAmount;
@override final  num interestRate;
@override final  String? endDate;
@override@JsonKey() final  String status;
@override final  String? settledDate;
@override final  num? calculatedInterest;
@override final  String? linkedRecordId;
@override@JsonKey() final  String itemCategory;
@override final  Object? createdAt;
@override final  Object? updatedAt;
 final  List<BackupItem> _items;
@override@JsonKey() List<BackupItem> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

 final  List<BackupPayment> _payments;
@override@JsonKey() List<BackupPayment> get payments {
  if (_payments is EqualUnmodifiableListView) return _payments;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_payments);
}


/// Create a copy of BackupRecord
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupRecordCopyWith<_BackupRecord> get copyWith => __$BackupRecordCopyWithImpl<_BackupRecord>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupRecordToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupRecord&&(identical(other.id, id) || other.id == id)&&(identical(other.transactionId, transactionId) || other.transactionId == transactionId)&&(identical(other.type, type) || other.type == type)&&(identical(other.borrowerId, borrowerId) || other.borrowerId == borrowerId)&&(identical(other.lenderId, lenderId) || other.lenderId == lenderId)&&(identical(other.customerId, customerId) || other.customerId == customerId)&&(identical(other.customerName, customerName) || other.customerName == customerName)&&(identical(other.startDate, startDate) || other.startDate == startDate)&&(identical(other.principalAmount, principalAmount) || other.principalAmount == principalAmount)&&(identical(other.interestRate, interestRate) || other.interestRate == interestRate)&&(identical(other.endDate, endDate) || other.endDate == endDate)&&(identical(other.status, status) || other.status == status)&&(identical(other.settledDate, settledDate) || other.settledDate == settledDate)&&(identical(other.calculatedInterest, calculatedInterest) || other.calculatedInterest == calculatedInterest)&&(identical(other.linkedRecordId, linkedRecordId) || other.linkedRecordId == linkedRecordId)&&(identical(other.itemCategory, itemCategory) || other.itemCategory == itemCategory)&&const DeepCollectionEquality().equals(other.createdAt, createdAt)&&const DeepCollectionEquality().equals(other.updatedAt, updatedAt)&&const DeepCollectionEquality().equals(other.items, _items)&&const DeepCollectionEquality().equals(other.payments, _payments));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,id,transactionId,type,borrowerId,lenderId,customerId,customerName,startDate,principalAmount,interestRate,endDate,status,settledDate,calculatedInterest,linkedRecordId,itemCategory,const DeepCollectionEquality().hash(createdAt),const DeepCollectionEquality().hash(updatedAt),const DeepCollectionEquality().hash(_items),const DeepCollectionEquality().hash(_payments)]);
}

@override
String toString() {
    return 'BackupRecord(id: $id, transactionId: $transactionId, type: $type, borrowerId: $borrowerId, lenderId: $lenderId, customerId: $customerId, customerName: $customerName, startDate: $startDate, principalAmount: $principalAmount, interestRate: $interestRate, endDate: $endDate, status: $status, settledDate: $settledDate, calculatedInterest: $calculatedInterest, linkedRecordId: $linkedRecordId, itemCategory: $itemCategory, createdAt: $createdAt, updatedAt: $updatedAt, items: $items, payments: $payments)';
}


}

/// @nodoc
abstract mixin class _$BackupRecordCopyWith<$Res> implements $BackupRecordCopyWith<$Res> {
  factory _$BackupRecordCopyWith(_BackupRecord value, $Res Function(_BackupRecord) _then) = __$BackupRecordCopyWithImpl;
@override @useResult
$Res call({
 String? id, String transactionId, String type, String? borrowerId, String? lenderId, String? customerId, String? customerName, String startDate, num principalAmount, num interestRate, String? endDate, String status, String? settledDate, num? calculatedInterest, String? linkedRecordId, String itemCategory, Object? createdAt, Object? updatedAt, List<BackupItem> items, List<BackupPayment> payments
});




}
/// @nodoc
class __$BackupRecordCopyWithImpl<$Res>
    implements _$BackupRecordCopyWith<$Res> {
  __$BackupRecordCopyWithImpl(this._self, this._then);

  final _BackupRecord _self;
  final $Res Function(_BackupRecord) _then;

/// Create a copy of BackupRecord
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? transactionId = null,Object? type = null,Object? borrowerId = freezed,Object? lenderId = freezed,Object? customerId = freezed,Object? customerName = freezed,Object? startDate = null,Object? principalAmount = null,Object? interestRate = null,Object? endDate = freezed,Object? status = null,Object? settledDate = freezed,Object? calculatedInterest = freezed,Object? linkedRecordId = freezed,Object? itemCategory = null,Object? createdAt = freezed,Object? updatedAt = freezed,Object? items = null,Object? payments = null,}) {
  return _then(_BackupRecord(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,transactionId: null == transactionId ? _self.transactionId : transactionId // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,borrowerId: freezed == borrowerId ? _self.borrowerId : borrowerId // ignore: cast_nullable_to_non_nullable
as String?,lenderId: freezed == lenderId ? _self.lenderId : lenderId // ignore: cast_nullable_to_non_nullable
as String?,customerId: freezed == customerId ? _self.customerId : customerId // ignore: cast_nullable_to_non_nullable
as String?,customerName: freezed == customerName ? _self.customerName : customerName // ignore: cast_nullable_to_non_nullable
as String?,startDate: null == startDate ? _self.startDate : startDate // ignore: cast_nullable_to_non_nullable
as String,principalAmount: null == principalAmount ? _self.principalAmount : principalAmount // ignore: cast_nullable_to_non_nullable
as num,interestRate: null == interestRate ? _self.interestRate : interestRate // ignore: cast_nullable_to_non_nullable
as num,endDate: freezed == endDate ? _self.endDate : endDate // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,settledDate: freezed == settledDate ? _self.settledDate : settledDate // ignore: cast_nullable_to_non_nullable
as String?,calculatedInterest: freezed == calculatedInterest ? _self.calculatedInterest : calculatedInterest // ignore: cast_nullable_to_non_nullable
as num?,linkedRecordId: freezed == linkedRecordId ? _self.linkedRecordId : linkedRecordId // ignore: cast_nullable_to_non_nullable
as String?,itemCategory: null == itemCategory ? _self.itemCategory : itemCategory // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt ,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt ,items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<BackupItem>,payments: null == payments ? _self._payments : payments // ignore: cast_nullable_to_non_nullable
as List<BackupPayment>,
  ));
}


}


/// @nodoc
mixin _$BackupRetiredId {

 String get kind; String get displayId; Object? get retiredAt;
/// Create a copy of BackupRetiredId
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupRetiredIdCopyWith<BackupRetiredId> get copyWith => _$BackupRetiredIdCopyWithImpl<BackupRetiredId>(this as BackupRetiredId, _$identity);

  /// Serializes this BackupRetiredId to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupRetiredId;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupRetiredId&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.displayId, _this.displayId) || other.displayId == _this.displayId)&&const DeepCollectionEquality().equals(other.retiredAt, _this.retiredAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupRetiredId;
  return Object.hash(runtimeType,_this.kind,_this.displayId,const DeepCollectionEquality().hash(_this.retiredAt));
}

@override
String toString() {
  final _this = this as BackupRetiredId;
  return 'BackupRetiredId(kind: ${_this.kind}, displayId: ${_this.displayId}, retiredAt: ${_this.retiredAt})';
}


}

/// @nodoc
abstract mixin class $BackupRetiredIdCopyWith<$Res>  {
  factory $BackupRetiredIdCopyWith(BackupRetiredId value, $Res Function(BackupRetiredId) _then) = _$BackupRetiredIdCopyWithImpl;
@useResult
$Res call({
 String kind, String displayId, Object? retiredAt
});




}
/// @nodoc
class _$BackupRetiredIdCopyWithImpl<$Res>
    implements $BackupRetiredIdCopyWith<$Res> {
  _$BackupRetiredIdCopyWithImpl(this._self, this._then);

  final BackupRetiredId _self;
  final $Res Function(BackupRetiredId) _then;

/// Create a copy of BackupRetiredId
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? kind = null,Object? displayId = null,Object? retiredAt = freezed,}) {
  return _then(BackupRetiredId(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,displayId: null == displayId ? _self.displayId : displayId // ignore: cast_nullable_to_non_nullable
as String,retiredAt: freezed == retiredAt ? _self.retiredAt : retiredAt ,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupRetiredId].
extension BackupRetiredIdPatterns on BackupRetiredId {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupRetiredId value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupRetiredId() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupRetiredId value)  $default,){
final _that = this;
switch (_that) {
case _BackupRetiredId():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupRetiredId value)?  $default,){
final _that = this;
switch (_that) {
case _BackupRetiredId() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String kind,  String displayId,  Object? retiredAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupRetiredId() when $default != null:
return $default(_that.kind,_that.displayId,_that.retiredAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String kind,  String displayId,  Object? retiredAt)  $default,) {final _that = this;
switch (_that) {
case _BackupRetiredId():
return $default(_that.kind,_that.displayId,_that.retiredAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String kind,  String displayId,  Object? retiredAt)?  $default,) {final _that = this;
switch (_that) {
case _BackupRetiredId() when $default != null:
return $default(_that.kind,_that.displayId,_that.retiredAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupRetiredId implements BackupRetiredId {
  const _BackupRetiredId({required this.kind, required this.displayId, this.retiredAt});
  factory _BackupRetiredId.fromJson(Map<String, dynamic> json) => _$BackupRetiredIdFromJson(json);

@override final  String kind;
@override final  String displayId;
@override final  Object? retiredAt;

/// Create a copy of BackupRetiredId
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupRetiredIdCopyWith<_BackupRetiredId> get copyWith => __$BackupRetiredIdCopyWithImpl<_BackupRetiredId>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupRetiredIdToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupRetiredId&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.displayId, displayId) || other.displayId == displayId)&&const DeepCollectionEquality().equals(other.retiredAt, retiredAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,kind,displayId,const DeepCollectionEquality().hash(retiredAt));
}

@override
String toString() {
    return 'BackupRetiredId(kind: $kind, displayId: $displayId, retiredAt: $retiredAt)';
}


}

/// @nodoc
abstract mixin class _$BackupRetiredIdCopyWith<$Res> implements $BackupRetiredIdCopyWith<$Res> {
  factory _$BackupRetiredIdCopyWith(_BackupRetiredId value, $Res Function(_BackupRetiredId) _then) = __$BackupRetiredIdCopyWithImpl;
@override @useResult
$Res call({
 String kind, String displayId, Object? retiredAt
});




}
/// @nodoc
class __$BackupRetiredIdCopyWithImpl<$Res>
    implements _$BackupRetiredIdCopyWith<$Res> {
  __$BackupRetiredIdCopyWithImpl(this._self, this._then);

  final _BackupRetiredId _self;
  final $Res Function(_BackupRetiredId) _then;

/// Create a copy of BackupRetiredId
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? displayId = null,Object? retiredAt = freezed,}) {
  return _then(_BackupRetiredId(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,displayId: null == displayId ? _self.displayId : displayId // ignore: cast_nullable_to_non_nullable
as String,retiredAt: freezed == retiredAt ? _self.retiredAt : retiredAt ,
  ));
}


}


/// @nodoc
mixin _$BackupAuditEntry {

 String? get id; String get entityKind; String get entityId; String get recordDisplayId; String get action; Object? get changedAt; String? get oldValue; String? get newValue; String? get prevHash; String? get hash;
/// Create a copy of BackupAuditEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupAuditEntryCopyWith<BackupAuditEntry> get copyWith => _$BackupAuditEntryCopyWithImpl<BackupAuditEntry>(this as BackupAuditEntry, _$identity);

  /// Serializes this BackupAuditEntry to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupAuditEntry;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupAuditEntry&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.entityKind, _this.entityKind) || other.entityKind == _this.entityKind)&&(identical(other.entityId, _this.entityId) || other.entityId == _this.entityId)&&(identical(other.recordDisplayId, _this.recordDisplayId) || other.recordDisplayId == _this.recordDisplayId)&&(identical(other.action, _this.action) || other.action == _this.action)&&const DeepCollectionEquality().equals(other.changedAt, _this.changedAt)&&(identical(other.oldValue, _this.oldValue) || other.oldValue == _this.oldValue)&&(identical(other.newValue, _this.newValue) || other.newValue == _this.newValue)&&(identical(other.prevHash, _this.prevHash) || other.prevHash == _this.prevHash)&&(identical(other.hash, _this.hash) || other.hash == _this.hash));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupAuditEntry;
  return Object.hash(runtimeType,_this.id,_this.entityKind,_this.entityId,_this.recordDisplayId,_this.action,const DeepCollectionEquality().hash(_this.changedAt),_this.oldValue,_this.newValue,_this.prevHash,_this.hash);
}

@override
String toString() {
  final _this = this as BackupAuditEntry;
  return 'BackupAuditEntry(id: ${_this.id}, entityKind: ${_this.entityKind}, entityId: ${_this.entityId}, recordDisplayId: ${_this.recordDisplayId}, action: ${_this.action}, changedAt: ${_this.changedAt}, oldValue: ${_this.oldValue}, newValue: ${_this.newValue}, prevHash: ${_this.prevHash}, hash: ${_this.hash})';
}


}

/// @nodoc
abstract mixin class $BackupAuditEntryCopyWith<$Res>  {
  factory $BackupAuditEntryCopyWith(BackupAuditEntry value, $Res Function(BackupAuditEntry) _then) = _$BackupAuditEntryCopyWithImpl;
@useResult
$Res call({
 String? id, String entityKind, String entityId, String recordDisplayId, String action, Object? changedAt, String? oldValue, String? newValue, String? prevHash, String? hash
});




}
/// @nodoc
class _$BackupAuditEntryCopyWithImpl<$Res>
    implements $BackupAuditEntryCopyWith<$Res> {
  _$BackupAuditEntryCopyWithImpl(this._self, this._then);

  final BackupAuditEntry _self;
  final $Res Function(BackupAuditEntry) _then;

/// Create a copy of BackupAuditEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? entityKind = null,Object? entityId = null,Object? recordDisplayId = null,Object? action = null,Object? changedAt = freezed,Object? oldValue = freezed,Object? newValue = freezed,Object? prevHash = freezed,Object? hash = freezed,}) {
  return _then(BackupAuditEntry(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,entityKind: null == entityKind ? _self.entityKind : entityKind // ignore: cast_nullable_to_non_nullable
as String,entityId: null == entityId ? _self.entityId : entityId // ignore: cast_nullable_to_non_nullable
as String,recordDisplayId: null == recordDisplayId ? _self.recordDisplayId : recordDisplayId // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,changedAt: freezed == changedAt ? _self.changedAt : changedAt ,oldValue: freezed == oldValue ? _self.oldValue : oldValue // ignore: cast_nullable_to_non_nullable
as String?,newValue: freezed == newValue ? _self.newValue : newValue // ignore: cast_nullable_to_non_nullable
as String?,prevHash: freezed == prevHash ? _self.prevHash : prevHash // ignore: cast_nullable_to_non_nullable
as String?,hash: freezed == hash ? _self.hash : hash // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupAuditEntry].
extension BackupAuditEntryPatterns on BackupAuditEntry {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupAuditEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupAuditEntry() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupAuditEntry value)  $default,){
final _that = this;
switch (_that) {
case _BackupAuditEntry():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupAuditEntry value)?  $default,){
final _that = this;
switch (_that) {
case _BackupAuditEntry() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id,  String entityKind,  String entityId,  String recordDisplayId,  String action,  Object? changedAt,  String? oldValue,  String? newValue,  String? prevHash,  String? hash)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupAuditEntry() when $default != null:
return $default(_that.id,_that.entityKind,_that.entityId,_that.recordDisplayId,_that.action,_that.changedAt,_that.oldValue,_that.newValue,_that.prevHash,_that.hash);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id,  String entityKind,  String entityId,  String recordDisplayId,  String action,  Object? changedAt,  String? oldValue,  String? newValue,  String? prevHash,  String? hash)  $default,) {final _that = this;
switch (_that) {
case _BackupAuditEntry():
return $default(_that.id,_that.entityKind,_that.entityId,_that.recordDisplayId,_that.action,_that.changedAt,_that.oldValue,_that.newValue,_that.prevHash,_that.hash);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id,  String entityKind,  String entityId,  String recordDisplayId,  String action,  Object? changedAt,  String? oldValue,  String? newValue,  String? prevHash,  String? hash)?  $default,) {final _that = this;
switch (_that) {
case _BackupAuditEntry() when $default != null:
return $default(_that.id,_that.entityKind,_that.entityId,_that.recordDisplayId,_that.action,_that.changedAt,_that.oldValue,_that.newValue,_that.prevHash,_that.hash);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupAuditEntry implements BackupAuditEntry {
  const _BackupAuditEntry({this.id, required this.entityKind, required this.entityId, required this.recordDisplayId, required this.action, this.changedAt, this.oldValue, this.newValue, this.prevHash, this.hash});
  factory _BackupAuditEntry.fromJson(Map<String, dynamic> json) => _$BackupAuditEntryFromJson(json);

@override final  String? id;
@override final  String entityKind;
@override final  String entityId;
@override final  String recordDisplayId;
@override final  String action;
@override final  Object? changedAt;
@override final  String? oldValue;
@override final  String? newValue;
@override final  String? prevHash;
@override final  String? hash;

/// Create a copy of BackupAuditEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupAuditEntryCopyWith<_BackupAuditEntry> get copyWith => __$BackupAuditEntryCopyWithImpl<_BackupAuditEntry>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupAuditEntryToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupAuditEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.entityKind, entityKind) || other.entityKind == entityKind)&&(identical(other.entityId, entityId) || other.entityId == entityId)&&(identical(other.recordDisplayId, recordDisplayId) || other.recordDisplayId == recordDisplayId)&&(identical(other.action, action) || other.action == action)&&const DeepCollectionEquality().equals(other.changedAt, changedAt)&&(identical(other.oldValue, oldValue) || other.oldValue == oldValue)&&(identical(other.newValue, newValue) || other.newValue == newValue)&&(identical(other.prevHash, prevHash) || other.prevHash == prevHash)&&(identical(other.hash, hash) || other.hash == hash));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,entityKind,entityId,recordDisplayId,action,const DeepCollectionEquality().hash(changedAt),oldValue,newValue,prevHash,hash);
}

@override
String toString() {
    return 'BackupAuditEntry(id: $id, entityKind: $entityKind, entityId: $entityId, recordDisplayId: $recordDisplayId, action: $action, changedAt: $changedAt, oldValue: $oldValue, newValue: $newValue, prevHash: $prevHash, hash: $hash)';
}


}

/// @nodoc
abstract mixin class _$BackupAuditEntryCopyWith<$Res> implements $BackupAuditEntryCopyWith<$Res> {
  factory _$BackupAuditEntryCopyWith(_BackupAuditEntry value, $Res Function(_BackupAuditEntry) _then) = __$BackupAuditEntryCopyWithImpl;
@override @useResult
$Res call({
 String? id, String entityKind, String entityId, String recordDisplayId, String action, Object? changedAt, String? oldValue, String? newValue, String? prevHash, String? hash
});




}
/// @nodoc
class __$BackupAuditEntryCopyWithImpl<$Res>
    implements _$BackupAuditEntryCopyWith<$Res> {
  __$BackupAuditEntryCopyWithImpl(this._self, this._then);

  final _BackupAuditEntry _self;
  final $Res Function(_BackupAuditEntry) _then;

/// Create a copy of BackupAuditEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? entityKind = null,Object? entityId = null,Object? recordDisplayId = null,Object? action = null,Object? changedAt = freezed,Object? oldValue = freezed,Object? newValue = freezed,Object? prevHash = freezed,Object? hash = freezed,}) {
  return _then(_BackupAuditEntry(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,entityKind: null == entityKind ? _self.entityKind : entityKind // ignore: cast_nullable_to_non_nullable
as String,entityId: null == entityId ? _self.entityId : entityId // ignore: cast_nullable_to_non_nullable
as String,recordDisplayId: null == recordDisplayId ? _self.recordDisplayId : recordDisplayId // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,changedAt: freezed == changedAt ? _self.changedAt : changedAt ,oldValue: freezed == oldValue ? _self.oldValue : oldValue // ignore: cast_nullable_to_non_nullable
as String?,newValue: freezed == newValue ? _self.newValue : newValue // ignore: cast_nullable_to_non_nullable
as String?,prevHash: freezed == prevHash ? _self.prevHash : prevHash // ignore: cast_nullable_to_non_nullable
as String?,hash: freezed == hash ? _self.hash : hash // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$BackupManifest {

 int get borrowerCount; int get lenderCount; int get recordCount; int get itemCount; int get itemImageCount; int get paymentCount; int? get advanceCount; int get auditCount; int get retiredIdCount; int get principalSumPaise; int? get advanceAmountSumPaise; int get paymentAmountSumPaise; int get interestPaidSumPaise; int get dataRevision; String get payloadSha256;
/// Create a copy of BackupManifest
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupManifestCopyWith<BackupManifest> get copyWith => _$BackupManifestCopyWithImpl<BackupManifest>(this as BackupManifest, _$identity);

  /// Serializes this BackupManifest to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupManifest;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupManifest&&(identical(other.borrowerCount, _this.borrowerCount) || other.borrowerCount == _this.borrowerCount)&&(identical(other.lenderCount, _this.lenderCount) || other.lenderCount == _this.lenderCount)&&(identical(other.recordCount, _this.recordCount) || other.recordCount == _this.recordCount)&&(identical(other.itemCount, _this.itemCount) || other.itemCount == _this.itemCount)&&(identical(other.itemImageCount, _this.itemImageCount) || other.itemImageCount == _this.itemImageCount)&&(identical(other.paymentCount, _this.paymentCount) || other.paymentCount == _this.paymentCount)&&(identical(other.advanceCount, _this.advanceCount) || other.advanceCount == _this.advanceCount)&&(identical(other.auditCount, _this.auditCount) || other.auditCount == _this.auditCount)&&(identical(other.retiredIdCount, _this.retiredIdCount) || other.retiredIdCount == _this.retiredIdCount)&&(identical(other.principalSumPaise, _this.principalSumPaise) || other.principalSumPaise == _this.principalSumPaise)&&(identical(other.advanceAmountSumPaise, _this.advanceAmountSumPaise) || other.advanceAmountSumPaise == _this.advanceAmountSumPaise)&&(identical(other.paymentAmountSumPaise, _this.paymentAmountSumPaise) || other.paymentAmountSumPaise == _this.paymentAmountSumPaise)&&(identical(other.interestPaidSumPaise, _this.interestPaidSumPaise) || other.interestPaidSumPaise == _this.interestPaidSumPaise)&&(identical(other.dataRevision, _this.dataRevision) || other.dataRevision == _this.dataRevision)&&(identical(other.payloadSha256, _this.payloadSha256) || other.payloadSha256 == _this.payloadSha256));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupManifest;
  return Object.hash(runtimeType,_this.borrowerCount,_this.lenderCount,_this.recordCount,_this.itemCount,_this.itemImageCount,_this.paymentCount,_this.advanceCount,_this.auditCount,_this.retiredIdCount,_this.principalSumPaise,_this.advanceAmountSumPaise,_this.paymentAmountSumPaise,_this.interestPaidSumPaise,_this.dataRevision,_this.payloadSha256);
}

@override
String toString() {
  final _this = this as BackupManifest;
  return 'BackupManifest(borrowerCount: ${_this.borrowerCount}, lenderCount: ${_this.lenderCount}, recordCount: ${_this.recordCount}, itemCount: ${_this.itemCount}, itemImageCount: ${_this.itemImageCount}, paymentCount: ${_this.paymentCount}, advanceCount: ${_this.advanceCount}, auditCount: ${_this.auditCount}, retiredIdCount: ${_this.retiredIdCount}, principalSumPaise: ${_this.principalSumPaise}, advanceAmountSumPaise: ${_this.advanceAmountSumPaise}, paymentAmountSumPaise: ${_this.paymentAmountSumPaise}, interestPaidSumPaise: ${_this.interestPaidSumPaise}, dataRevision: ${_this.dataRevision}, payloadSha256: ${_this.payloadSha256})';
}


}

/// @nodoc
abstract mixin class $BackupManifestCopyWith<$Res>  {
  factory $BackupManifestCopyWith(BackupManifest value, $Res Function(BackupManifest) _then) = _$BackupManifestCopyWithImpl;
@useResult
$Res call({
 int borrowerCount, int lenderCount, int recordCount, int itemCount, int itemImageCount, int paymentCount, int? advanceCount, int auditCount, int retiredIdCount, int principalSumPaise, int? advanceAmountSumPaise, int paymentAmountSumPaise, int interestPaidSumPaise, int dataRevision, String payloadSha256
});




}
/// @nodoc
class _$BackupManifestCopyWithImpl<$Res>
    implements $BackupManifestCopyWith<$Res> {
  _$BackupManifestCopyWithImpl(this._self, this._then);

  final BackupManifest _self;
  final $Res Function(BackupManifest) _then;

/// Create a copy of BackupManifest
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? borrowerCount = null,Object? lenderCount = null,Object? recordCount = null,Object? itemCount = null,Object? itemImageCount = null,Object? paymentCount = null,Object? advanceCount = freezed,Object? auditCount = null,Object? retiredIdCount = null,Object? principalSumPaise = null,Object? advanceAmountSumPaise = freezed,Object? paymentAmountSumPaise = null,Object? interestPaidSumPaise = null,Object? dataRevision = null,Object? payloadSha256 = null,}) {
  return _then(BackupManifest(
borrowerCount: null == borrowerCount ? _self.borrowerCount : borrowerCount // ignore: cast_nullable_to_non_nullable
as int,lenderCount: null == lenderCount ? _self.lenderCount : lenderCount // ignore: cast_nullable_to_non_nullable
as int,recordCount: null == recordCount ? _self.recordCount : recordCount // ignore: cast_nullable_to_non_nullable
as int,itemCount: null == itemCount ? _self.itemCount : itemCount // ignore: cast_nullable_to_non_nullable
as int,itemImageCount: null == itemImageCount ? _self.itemImageCount : itemImageCount // ignore: cast_nullable_to_non_nullable
as int,paymentCount: null == paymentCount ? _self.paymentCount : paymentCount // ignore: cast_nullable_to_non_nullable
as int,advanceCount: freezed == advanceCount ? _self.advanceCount : advanceCount // ignore: cast_nullable_to_non_nullable
as int?,auditCount: null == auditCount ? _self.auditCount : auditCount // ignore: cast_nullable_to_non_nullable
as int,retiredIdCount: null == retiredIdCount ? _self.retiredIdCount : retiredIdCount // ignore: cast_nullable_to_non_nullable
as int,principalSumPaise: null == principalSumPaise ? _self.principalSumPaise : principalSumPaise // ignore: cast_nullable_to_non_nullable
as int,advanceAmountSumPaise: freezed == advanceAmountSumPaise ? _self.advanceAmountSumPaise : advanceAmountSumPaise // ignore: cast_nullable_to_non_nullable
as int?,paymentAmountSumPaise: null == paymentAmountSumPaise ? _self.paymentAmountSumPaise : paymentAmountSumPaise // ignore: cast_nullable_to_non_nullable
as int,interestPaidSumPaise: null == interestPaidSumPaise ? _self.interestPaidSumPaise : interestPaidSumPaise // ignore: cast_nullable_to_non_nullable
as int,dataRevision: null == dataRevision ? _self.dataRevision : dataRevision // ignore: cast_nullable_to_non_nullable
as int,payloadSha256: null == payloadSha256 ? _self.payloadSha256 : payloadSha256 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupManifest].
extension BackupManifestPatterns on BackupManifest {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupManifest value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupManifest() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupManifest value)  $default,){
final _that = this;
switch (_that) {
case _BackupManifest():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupManifest value)?  $default,){
final _that = this;
switch (_that) {
case _BackupManifest() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int borrowerCount,  int lenderCount,  int recordCount,  int itemCount,  int itemImageCount,  int paymentCount,  int? advanceCount,  int auditCount,  int retiredIdCount,  int principalSumPaise,  int? advanceAmountSumPaise,  int paymentAmountSumPaise,  int interestPaidSumPaise,  int dataRevision,  String payloadSha256)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupManifest() when $default != null:
return $default(_that.borrowerCount,_that.lenderCount,_that.recordCount,_that.itemCount,_that.itemImageCount,_that.paymentCount,_that.advanceCount,_that.auditCount,_that.retiredIdCount,_that.principalSumPaise,_that.advanceAmountSumPaise,_that.paymentAmountSumPaise,_that.interestPaidSumPaise,_that.dataRevision,_that.payloadSha256);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int borrowerCount,  int lenderCount,  int recordCount,  int itemCount,  int itemImageCount,  int paymentCount,  int? advanceCount,  int auditCount,  int retiredIdCount,  int principalSumPaise,  int? advanceAmountSumPaise,  int paymentAmountSumPaise,  int interestPaidSumPaise,  int dataRevision,  String payloadSha256)  $default,) {final _that = this;
switch (_that) {
case _BackupManifest():
return $default(_that.borrowerCount,_that.lenderCount,_that.recordCount,_that.itemCount,_that.itemImageCount,_that.paymentCount,_that.advanceCount,_that.auditCount,_that.retiredIdCount,_that.principalSumPaise,_that.advanceAmountSumPaise,_that.paymentAmountSumPaise,_that.interestPaidSumPaise,_that.dataRevision,_that.payloadSha256);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int borrowerCount,  int lenderCount,  int recordCount,  int itemCount,  int itemImageCount,  int paymentCount,  int? advanceCount,  int auditCount,  int retiredIdCount,  int principalSumPaise,  int? advanceAmountSumPaise,  int paymentAmountSumPaise,  int interestPaidSumPaise,  int dataRevision,  String payloadSha256)?  $default,) {final _that = this;
switch (_that) {
case _BackupManifest() when $default != null:
return $default(_that.borrowerCount,_that.lenderCount,_that.recordCount,_that.itemCount,_that.itemImageCount,_that.paymentCount,_that.advanceCount,_that.auditCount,_that.retiredIdCount,_that.principalSumPaise,_that.advanceAmountSumPaise,_that.paymentAmountSumPaise,_that.interestPaidSumPaise,_that.dataRevision,_that.payloadSha256);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupManifest implements BackupManifest {
  const _BackupManifest({required this.borrowerCount, required this.lenderCount, required this.recordCount, required this.itemCount, required this.itemImageCount, required this.paymentCount, this.advanceCount, required this.auditCount, required this.retiredIdCount, required this.principalSumPaise, this.advanceAmountSumPaise, required this.paymentAmountSumPaise, required this.interestPaidSumPaise, required this.dataRevision, required this.payloadSha256});
  factory _BackupManifest.fromJson(Map<String, dynamic> json) => _$BackupManifestFromJson(json);

@override final  int borrowerCount;
@override final  int lenderCount;
@override final  int recordCount;
@override final  int itemCount;
@override final  int itemImageCount;
@override final  int paymentCount;
@override final  int? advanceCount;
@override final  int auditCount;
@override final  int retiredIdCount;
@override final  int principalSumPaise;
@override final  int? advanceAmountSumPaise;
@override final  int paymentAmountSumPaise;
@override final  int interestPaidSumPaise;
@override final  int dataRevision;
@override final  String payloadSha256;

/// Create a copy of BackupManifest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupManifestCopyWith<_BackupManifest> get copyWith => __$BackupManifestCopyWithImpl<_BackupManifest>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupManifestToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupManifest&&(identical(other.borrowerCount, borrowerCount) || other.borrowerCount == borrowerCount)&&(identical(other.lenderCount, lenderCount) || other.lenderCount == lenderCount)&&(identical(other.recordCount, recordCount) || other.recordCount == recordCount)&&(identical(other.itemCount, itemCount) || other.itemCount == itemCount)&&(identical(other.itemImageCount, itemImageCount) || other.itemImageCount == itemImageCount)&&(identical(other.paymentCount, paymentCount) || other.paymentCount == paymentCount)&&(identical(other.advanceCount, advanceCount) || other.advanceCount == advanceCount)&&(identical(other.auditCount, auditCount) || other.auditCount == auditCount)&&(identical(other.retiredIdCount, retiredIdCount) || other.retiredIdCount == retiredIdCount)&&(identical(other.principalSumPaise, principalSumPaise) || other.principalSumPaise == principalSumPaise)&&(identical(other.advanceAmountSumPaise, advanceAmountSumPaise) || other.advanceAmountSumPaise == advanceAmountSumPaise)&&(identical(other.paymentAmountSumPaise, paymentAmountSumPaise) || other.paymentAmountSumPaise == paymentAmountSumPaise)&&(identical(other.interestPaidSumPaise, interestPaidSumPaise) || other.interestPaidSumPaise == interestPaidSumPaise)&&(identical(other.dataRevision, dataRevision) || other.dataRevision == dataRevision)&&(identical(other.payloadSha256, payloadSha256) || other.payloadSha256 == payloadSha256));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,borrowerCount,lenderCount,recordCount,itemCount,itemImageCount,paymentCount,advanceCount,auditCount,retiredIdCount,principalSumPaise,advanceAmountSumPaise,paymentAmountSumPaise,interestPaidSumPaise,dataRevision,payloadSha256);
}

@override
String toString() {
    return 'BackupManifest(borrowerCount: $borrowerCount, lenderCount: $lenderCount, recordCount: $recordCount, itemCount: $itemCount, itemImageCount: $itemImageCount, paymentCount: $paymentCount, advanceCount: $advanceCount, auditCount: $auditCount, retiredIdCount: $retiredIdCount, principalSumPaise: $principalSumPaise, advanceAmountSumPaise: $advanceAmountSumPaise, paymentAmountSumPaise: $paymentAmountSumPaise, interestPaidSumPaise: $interestPaidSumPaise, dataRevision: $dataRevision, payloadSha256: $payloadSha256)';
}


}

/// @nodoc
abstract mixin class _$BackupManifestCopyWith<$Res> implements $BackupManifestCopyWith<$Res> {
  factory _$BackupManifestCopyWith(_BackupManifest value, $Res Function(_BackupManifest) _then) = __$BackupManifestCopyWithImpl;
@override @useResult
$Res call({
 int borrowerCount, int lenderCount, int recordCount, int itemCount, int itemImageCount, int paymentCount, int? advanceCount, int auditCount, int retiredIdCount, int principalSumPaise, int? advanceAmountSumPaise, int paymentAmountSumPaise, int interestPaidSumPaise, int dataRevision, String payloadSha256
});




}
/// @nodoc
class __$BackupManifestCopyWithImpl<$Res>
    implements _$BackupManifestCopyWith<$Res> {
  __$BackupManifestCopyWithImpl(this._self, this._then);

  final _BackupManifest _self;
  final $Res Function(_BackupManifest) _then;

/// Create a copy of BackupManifest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? borrowerCount = null,Object? lenderCount = null,Object? recordCount = null,Object? itemCount = null,Object? itemImageCount = null,Object? paymentCount = null,Object? advanceCount = freezed,Object? auditCount = null,Object? retiredIdCount = null,Object? principalSumPaise = null,Object? advanceAmountSumPaise = freezed,Object? paymentAmountSumPaise = null,Object? interestPaidSumPaise = null,Object? dataRevision = null,Object? payloadSha256 = null,}) {
  return _then(_BackupManifest(
borrowerCount: null == borrowerCount ? _self.borrowerCount : borrowerCount // ignore: cast_nullable_to_non_nullable
as int,lenderCount: null == lenderCount ? _self.lenderCount : lenderCount // ignore: cast_nullable_to_non_nullable
as int,recordCount: null == recordCount ? _self.recordCount : recordCount // ignore: cast_nullable_to_non_nullable
as int,itemCount: null == itemCount ? _self.itemCount : itemCount // ignore: cast_nullable_to_non_nullable
as int,itemImageCount: null == itemImageCount ? _self.itemImageCount : itemImageCount // ignore: cast_nullable_to_non_nullable
as int,paymentCount: null == paymentCount ? _self.paymentCount : paymentCount // ignore: cast_nullable_to_non_nullable
as int,advanceCount: freezed == advanceCount ? _self.advanceCount : advanceCount // ignore: cast_nullable_to_non_nullable
as int?,auditCount: null == auditCount ? _self.auditCount : auditCount // ignore: cast_nullable_to_non_nullable
as int,retiredIdCount: null == retiredIdCount ? _self.retiredIdCount : retiredIdCount // ignore: cast_nullable_to_non_nullable
as int,principalSumPaise: null == principalSumPaise ? _self.principalSumPaise : principalSumPaise // ignore: cast_nullable_to_non_nullable
as int,advanceAmountSumPaise: freezed == advanceAmountSumPaise ? _self.advanceAmountSumPaise : advanceAmountSumPaise // ignore: cast_nullable_to_non_nullable
as int?,paymentAmountSumPaise: null == paymentAmountSumPaise ? _self.paymentAmountSumPaise : paymentAmountSumPaise // ignore: cast_nullable_to_non_nullable
as int,interestPaidSumPaise: null == interestPaidSumPaise ? _self.interestPaidSumPaise : interestPaidSumPaise // ignore: cast_nullable_to_non_nullable
as int,dataRevision: null == dataRevision ? _self.dataRevision : dataRevision // ignore: cast_nullable_to_non_nullable
as int,payloadSha256: null == payloadSha256 ? _self.payloadSha256 : payloadSha256 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$BackupWrapper {

 String? get backupVersion; String? get exportedAt; BackupSettings? get settings; List<BackupItemRate>? get itemRates; List<BackupBorrower> get borrowers; List<BackupLender>? get lenders; List<BackupRecord> get records; List<BackupAdvance> get advances; List<BackupRetiredId> get retiredIds; List<BackupAuditEntry>? get auditLog; BackupManifest? get manifest;
/// Create a copy of BackupWrapper
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupWrapperCopyWith<BackupWrapper> get copyWith => _$BackupWrapperCopyWithImpl<BackupWrapper>(this as BackupWrapper, _$identity);

  /// Serializes this BackupWrapper to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BackupWrapper;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupWrapper&&(identical(other.backupVersion, _this.backupVersion) || other.backupVersion == _this.backupVersion)&&(identical(other.exportedAt, _this.exportedAt) || other.exportedAt == _this.exportedAt)&&(identical(other.settings, _this.settings) || other.settings == _this.settings)&&const DeepCollectionEquality().equals(other.itemRates, _this.itemRates)&&const DeepCollectionEquality().equals(other.borrowers, _this.borrowers)&&const DeepCollectionEquality().equals(other.lenders, _this.lenders)&&const DeepCollectionEquality().equals(other.records, _this.records)&&const DeepCollectionEquality().equals(other.advances, _this.advances)&&const DeepCollectionEquality().equals(other.retiredIds, _this.retiredIds)&&const DeepCollectionEquality().equals(other.auditLog, _this.auditLog)&&(identical(other.manifest, _this.manifest) || other.manifest == _this.manifest));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BackupWrapper;
  return Object.hash(runtimeType,_this.backupVersion,_this.exportedAt,_this.settings,const DeepCollectionEquality().hash(_this.itemRates),const DeepCollectionEquality().hash(_this.borrowers),const DeepCollectionEquality().hash(_this.lenders),const DeepCollectionEquality().hash(_this.records),const DeepCollectionEquality().hash(_this.advances),const DeepCollectionEquality().hash(_this.retiredIds),const DeepCollectionEquality().hash(_this.auditLog),_this.manifest);
}

@override
String toString() {
  final _this = this as BackupWrapper;
  return 'BackupWrapper(backupVersion: ${_this.backupVersion}, exportedAt: ${_this.exportedAt}, settings: ${_this.settings}, itemRates: ${_this.itemRates}, borrowers: ${_this.borrowers}, lenders: ${_this.lenders}, records: ${_this.records}, advances: ${_this.advances}, retiredIds: ${_this.retiredIds}, auditLog: ${_this.auditLog}, manifest: ${_this.manifest})';
}


}

/// @nodoc
abstract mixin class $BackupWrapperCopyWith<$Res>  {
  factory $BackupWrapperCopyWith(BackupWrapper value, $Res Function(BackupWrapper) _then) = _$BackupWrapperCopyWithImpl;
@useResult
$Res call({
 String? backupVersion, String? exportedAt, BackupSettings? settings, List<BackupItemRate>? itemRates, List<BackupBorrower> borrowers, List<BackupLender>? lenders, List<BackupRecord> records, List<BackupAdvance> advances, List<BackupRetiredId> retiredIds, List<BackupAuditEntry>? auditLog, BackupManifest? manifest
});


$BackupSettingsCopyWith<$Res>? get settings;$BackupManifestCopyWith<$Res>? get manifest;

}
/// @nodoc
class _$BackupWrapperCopyWithImpl<$Res>
    implements $BackupWrapperCopyWith<$Res> {
  _$BackupWrapperCopyWithImpl(this._self, this._then);

  final BackupWrapper _self;
  final $Res Function(BackupWrapper) _then;

/// Create a copy of BackupWrapper
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? backupVersion = freezed,Object? exportedAt = freezed,Object? settings = freezed,Object? itemRates = freezed,Object? borrowers = null,Object? lenders = freezed,Object? records = null,Object? advances = null,Object? retiredIds = null,Object? auditLog = freezed,Object? manifest = freezed,}) {
  return _then(BackupWrapper(
backupVersion: freezed == backupVersion ? _self.backupVersion : backupVersion // ignore: cast_nullable_to_non_nullable
as String?,exportedAt: freezed == exportedAt ? _self.exportedAt : exportedAt // ignore: cast_nullable_to_non_nullable
as String?,settings: freezed == settings ? _self.settings : settings // ignore: cast_nullable_to_non_nullable
as BackupSettings?,itemRates: freezed == itemRates ? _self.itemRates : itemRates // ignore: cast_nullable_to_non_nullable
as List<BackupItemRate>?,borrowers: null == borrowers ? _self.borrowers : borrowers // ignore: cast_nullable_to_non_nullable
as List<BackupBorrower>,lenders: freezed == lenders ? _self.lenders : lenders // ignore: cast_nullable_to_non_nullable
as List<BackupLender>?,records: null == records ? _self.records : records // ignore: cast_nullable_to_non_nullable
as List<BackupRecord>,advances: null == advances ? _self.advances : advances // ignore: cast_nullable_to_non_nullable
as List<BackupAdvance>,retiredIds: null == retiredIds ? _self.retiredIds : retiredIds // ignore: cast_nullable_to_non_nullable
as List<BackupRetiredId>,auditLog: freezed == auditLog ? _self.auditLog : auditLog // ignore: cast_nullable_to_non_nullable
as List<BackupAuditEntry>?,manifest: freezed == manifest ? _self.manifest : manifest // ignore: cast_nullable_to_non_nullable
as BackupManifest?,
  ));
}
/// Create a copy of BackupWrapper
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BackupSettingsCopyWith<$Res>? get settings {
    if (_self.settings == null) {
    return null;
  }

  return $BackupSettingsCopyWith<$Res>(_self.settings!, (value) {
    return _then(_self.copyWith(settings: value));
  });
}/// Create a copy of BackupWrapper
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BackupManifestCopyWith<$Res>? get manifest {
    if (_self.manifest == null) {
    return null;
  }

  return $BackupManifestCopyWith<$Res>(_self.manifest!, (value) {
    return _then(_self.copyWith(manifest: value));
  });
}
}


/// Adds pattern-matching-related methods to [BackupWrapper].
extension BackupWrapperPatterns on BackupWrapper {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupWrapper value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupWrapper() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupWrapper value)  $default,){
final _that = this;
switch (_that) {
case _BackupWrapper():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupWrapper value)?  $default,){
final _that = this;
switch (_that) {
case _BackupWrapper() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? backupVersion,  String? exportedAt,  BackupSettings? settings,  List<BackupItemRate>? itemRates,  List<BackupBorrower> borrowers,  List<BackupLender>? lenders,  List<BackupRecord> records,  List<BackupAdvance> advances,  List<BackupRetiredId> retiredIds,  List<BackupAuditEntry>? auditLog,  BackupManifest? manifest)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupWrapper() when $default != null:
return $default(_that.backupVersion,_that.exportedAt,_that.settings,_that.itemRates,_that.borrowers,_that.lenders,_that.records,_that.advances,_that.retiredIds,_that.auditLog,_that.manifest);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? backupVersion,  String? exportedAt,  BackupSettings? settings,  List<BackupItemRate>? itemRates,  List<BackupBorrower> borrowers,  List<BackupLender>? lenders,  List<BackupRecord> records,  List<BackupAdvance> advances,  List<BackupRetiredId> retiredIds,  List<BackupAuditEntry>? auditLog,  BackupManifest? manifest)  $default,) {final _that = this;
switch (_that) {
case _BackupWrapper():
return $default(_that.backupVersion,_that.exportedAt,_that.settings,_that.itemRates,_that.borrowers,_that.lenders,_that.records,_that.advances,_that.retiredIds,_that.auditLog,_that.manifest);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? backupVersion,  String? exportedAt,  BackupSettings? settings,  List<BackupItemRate>? itemRates,  List<BackupBorrower> borrowers,  List<BackupLender>? lenders,  List<BackupRecord> records,  List<BackupAdvance> advances,  List<BackupRetiredId> retiredIds,  List<BackupAuditEntry>? auditLog,  BackupManifest? manifest)?  $default,) {final _that = this;
switch (_that) {
case _BackupWrapper() when $default != null:
return $default(_that.backupVersion,_that.exportedAt,_that.settings,_that.itemRates,_that.borrowers,_that.lenders,_that.records,_that.advances,_that.retiredIds,_that.auditLog,_that.manifest);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupWrapper implements BackupWrapper {
  const _BackupWrapper({this.backupVersion, this.exportedAt, this.settings,  List<BackupItemRate>? itemRates,  List<BackupBorrower> borrowers = const <BackupBorrower>[],  List<BackupLender>? lenders,  List<BackupRecord> records = const <BackupRecord>[],  List<BackupAdvance> advances = const <BackupAdvance>[],  List<BackupRetiredId> retiredIds = const <BackupRetiredId>[],  List<BackupAuditEntry>? auditLog, this.manifest}): _itemRates = itemRates,_borrowers = borrowers,_lenders = lenders,_records = records,_advances = advances,_retiredIds = retiredIds,_auditLog = auditLog;
  factory _BackupWrapper.fromJson(Map<String, dynamic> json) => _$BackupWrapperFromJson(json);

@override final  String? backupVersion;
@override final  String? exportedAt;
@override final  BackupSettings? settings;
 final  List<BackupItemRate>? _itemRates;
@override List<BackupItemRate>? get itemRates {
  final value = _itemRates;
  if (value == null) return null;
  if (_itemRates is EqualUnmodifiableListView) return _itemRates;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

 final  List<BackupBorrower> _borrowers;
@override@JsonKey() List<BackupBorrower> get borrowers {
  if (_borrowers is EqualUnmodifiableListView) return _borrowers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_borrowers);
}

 final  List<BackupLender>? _lenders;
@override List<BackupLender>? get lenders {
  final value = _lenders;
  if (value == null) return null;
  if (_lenders is EqualUnmodifiableListView) return _lenders;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

 final  List<BackupRecord> _records;
@override@JsonKey() List<BackupRecord> get records {
  if (_records is EqualUnmodifiableListView) return _records;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_records);
}

 final  List<BackupAdvance> _advances;
@override@JsonKey() List<BackupAdvance> get advances {
  if (_advances is EqualUnmodifiableListView) return _advances;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_advances);
}

 final  List<BackupRetiredId> _retiredIds;
@override@JsonKey() List<BackupRetiredId> get retiredIds {
  if (_retiredIds is EqualUnmodifiableListView) return _retiredIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_retiredIds);
}

 final  List<BackupAuditEntry>? _auditLog;
@override List<BackupAuditEntry>? get auditLog {
  final value = _auditLog;
  if (value == null) return null;
  if (_auditLog is EqualUnmodifiableListView) return _auditLog;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

@override final  BackupManifest? manifest;

/// Create a copy of BackupWrapper
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupWrapperCopyWith<_BackupWrapper> get copyWith => __$BackupWrapperCopyWithImpl<_BackupWrapper>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupWrapperToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupWrapper&&(identical(other.backupVersion, backupVersion) || other.backupVersion == backupVersion)&&(identical(other.exportedAt, exportedAt) || other.exportedAt == exportedAt)&&(identical(other.settings, settings) || other.settings == settings)&&const DeepCollectionEquality().equals(other.itemRates, _itemRates)&&const DeepCollectionEquality().equals(other.borrowers, _borrowers)&&const DeepCollectionEquality().equals(other.lenders, _lenders)&&const DeepCollectionEquality().equals(other.records, _records)&&const DeepCollectionEquality().equals(other.advances, _advances)&&const DeepCollectionEquality().equals(other.retiredIds, _retiredIds)&&const DeepCollectionEquality().equals(other.auditLog, _auditLog)&&(identical(other.manifest, manifest) || other.manifest == manifest));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,backupVersion,exportedAt,settings,const DeepCollectionEquality().hash(_itemRates),const DeepCollectionEquality().hash(_borrowers),const DeepCollectionEquality().hash(_lenders),const DeepCollectionEquality().hash(_records),const DeepCollectionEquality().hash(_advances),const DeepCollectionEquality().hash(_retiredIds),const DeepCollectionEquality().hash(_auditLog),manifest);
}

@override
String toString() {
    return 'BackupWrapper(backupVersion: $backupVersion, exportedAt: $exportedAt, settings: $settings, itemRates: $itemRates, borrowers: $borrowers, lenders: $lenders, records: $records, advances: $advances, retiredIds: $retiredIds, auditLog: $auditLog, manifest: $manifest)';
}


}

/// @nodoc
abstract mixin class _$BackupWrapperCopyWith<$Res> implements $BackupWrapperCopyWith<$Res> {
  factory _$BackupWrapperCopyWith(_BackupWrapper value, $Res Function(_BackupWrapper) _then) = __$BackupWrapperCopyWithImpl;
@override @useResult
$Res call({
 String? backupVersion, String? exportedAt, BackupSettings? settings, List<BackupItemRate>? itemRates, List<BackupBorrower> borrowers, List<BackupLender>? lenders, List<BackupRecord> records, List<BackupAdvance> advances, List<BackupRetiredId> retiredIds, List<BackupAuditEntry>? auditLog, BackupManifest? manifest
});


@override $BackupSettingsCopyWith<$Res>? get settings;@override $BackupManifestCopyWith<$Res>? get manifest;

}
/// @nodoc
class __$BackupWrapperCopyWithImpl<$Res>
    implements _$BackupWrapperCopyWith<$Res> {
  __$BackupWrapperCopyWithImpl(this._self, this._then);

  final _BackupWrapper _self;
  final $Res Function(_BackupWrapper) _then;

/// Create a copy of BackupWrapper
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? backupVersion = freezed,Object? exportedAt = freezed,Object? settings = freezed,Object? itemRates = freezed,Object? borrowers = null,Object? lenders = freezed,Object? records = null,Object? advances = null,Object? retiredIds = null,Object? auditLog = freezed,Object? manifest = freezed,}) {
  return _then(_BackupWrapper(
backupVersion: freezed == backupVersion ? _self.backupVersion : backupVersion // ignore: cast_nullable_to_non_nullable
as String?,exportedAt: freezed == exportedAt ? _self.exportedAt : exportedAt // ignore: cast_nullable_to_non_nullable
as String?,settings: freezed == settings ? _self.settings : settings // ignore: cast_nullable_to_non_nullable
as BackupSettings?,itemRates: freezed == itemRates ? _self._itemRates : itemRates // ignore: cast_nullable_to_non_nullable
as List<BackupItemRate>?,borrowers: null == borrowers ? _self._borrowers : borrowers // ignore: cast_nullable_to_non_nullable
as List<BackupBorrower>,lenders: freezed == lenders ? _self._lenders : lenders // ignore: cast_nullable_to_non_nullable
as List<BackupLender>?,records: null == records ? _self._records : records // ignore: cast_nullable_to_non_nullable
as List<BackupRecord>,advances: null == advances ? _self._advances : advances // ignore: cast_nullable_to_non_nullable
as List<BackupAdvance>,retiredIds: null == retiredIds ? _self._retiredIds : retiredIds // ignore: cast_nullable_to_non_nullable
as List<BackupRetiredId>,auditLog: freezed == auditLog ? _self._auditLog : auditLog // ignore: cast_nullable_to_non_nullable
as List<BackupAuditEntry>?,manifest: freezed == manifest ? _self.manifest : manifest // ignore: cast_nullable_to_non_nullable
as BackupManifest?,
  ));
}

/// Create a copy of BackupWrapper
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BackupSettingsCopyWith<$Res>? get settings {
    if (_self.settings == null) {
    return null;
  }

  return $BackupSettingsCopyWith<$Res>(_self.settings!, (value) {
    return _then(_self.copyWith(settings: value));
  });
}/// Create a copy of BackupWrapper
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BackupManifestCopyWith<$Res>? get manifest {
    if (_self.manifest == null) {
    return null;
  }

  return $BackupManifestCopyWith<$Res>(_self.manifest!, (value) {
    return _then(_self.copyWith(manifest: value));
  });
}
}

// dart format on
