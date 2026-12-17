// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'late_arrival_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$LateArrivalNoticeModel {

 int get id; String get code; String get date; String get reason;@JsonKey(name: 'has_attachment') bool get hasAttachment;@JsonKey(name: 'attachment_name') String? get attachmentName;@JsonKey(name: 'submitted_at') String? get submittedAt; bool get unconfirmed;
/// Create a copy of LateArrivalNoticeModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LateArrivalNoticeModelCopyWith<LateArrivalNoticeModel> get copyWith => _$LateArrivalNoticeModelCopyWithImpl<LateArrivalNoticeModel>(this as LateArrivalNoticeModel, _$identity);

  /// Serializes this LateArrivalNoticeModel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LateArrivalNoticeModel&&(identical(other.id, id) || other.id == id)&&(identical(other.code, code) || other.code == code)&&(identical(other.date, date) || other.date == date)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.hasAttachment, hasAttachment) || other.hasAttachment == hasAttachment)&&(identical(other.attachmentName, attachmentName) || other.attachmentName == attachmentName)&&(identical(other.submittedAt, submittedAt) || other.submittedAt == submittedAt)&&(identical(other.unconfirmed, unconfirmed) || other.unconfirmed == unconfirmed));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,code,date,reason,hasAttachment,attachmentName,submittedAt,unconfirmed);

@override
String toString() {
  return 'LateArrivalNoticeModel(id: $id, code: $code, date: $date, reason: $reason, hasAttachment: $hasAttachment, attachmentName: $attachmentName, submittedAt: $submittedAt, unconfirmed: $unconfirmed)';
}


}

/// @nodoc
abstract mixin class $LateArrivalNoticeModelCopyWith<$Res>  {
  factory $LateArrivalNoticeModelCopyWith(LateArrivalNoticeModel value, $Res Function(LateArrivalNoticeModel) _then) = _$LateArrivalNoticeModelCopyWithImpl;
@useResult
$Res call({
 int id, String code, String date, String reason,@JsonKey(name: 'has_attachment') bool hasAttachment,@JsonKey(name: 'attachment_name') String? attachmentName,@JsonKey(name: 'submitted_at') String? submittedAt, bool unconfirmed
});




}
/// @nodoc
class _$LateArrivalNoticeModelCopyWithImpl<$Res>
    implements $LateArrivalNoticeModelCopyWith<$Res> {
  _$LateArrivalNoticeModelCopyWithImpl(this._self, this._then);

  final LateArrivalNoticeModel _self;
  final $Res Function(LateArrivalNoticeModel) _then;

/// Create a copy of LateArrivalNoticeModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? code = null,Object? date = null,Object? reason = null,Object? hasAttachment = null,Object? attachmentName = freezed,Object? submittedAt = freezed,Object? unconfirmed = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,hasAttachment: null == hasAttachment ? _self.hasAttachment : hasAttachment // ignore: cast_nullable_to_non_nullable
as bool,attachmentName: freezed == attachmentName ? _self.attachmentName : attachmentName // ignore: cast_nullable_to_non_nullable
as String?,submittedAt: freezed == submittedAt ? _self.submittedAt : submittedAt // ignore: cast_nullable_to_non_nullable
as String?,unconfirmed: null == unconfirmed ? _self.unconfirmed : unconfirmed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [LateArrivalNoticeModel].
extension LateArrivalNoticeModelPatterns on LateArrivalNoticeModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LateArrivalNoticeModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LateArrivalNoticeModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LateArrivalNoticeModel value)  $default,){
final _that = this;
switch (_that) {
case _LateArrivalNoticeModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LateArrivalNoticeModel value)?  $default,){
final _that = this;
switch (_that) {
case _LateArrivalNoticeModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  String code,  String date,  String reason, @JsonKey(name: 'has_attachment')  bool hasAttachment, @JsonKey(name: 'attachment_name')  String? attachmentName, @JsonKey(name: 'submitted_at')  String? submittedAt,  bool unconfirmed)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LateArrivalNoticeModel() when $default != null:
return $default(_that.id,_that.code,_that.date,_that.reason,_that.hasAttachment,_that.attachmentName,_that.submittedAt,_that.unconfirmed);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  String code,  String date,  String reason, @JsonKey(name: 'has_attachment')  bool hasAttachment, @JsonKey(name: 'attachment_name')  String? attachmentName, @JsonKey(name: 'submitted_at')  String? submittedAt,  bool unconfirmed)  $default,) {final _that = this;
switch (_that) {
case _LateArrivalNoticeModel():
return $default(_that.id,_that.code,_that.date,_that.reason,_that.hasAttachment,_that.attachmentName,_that.submittedAt,_that.unconfirmed);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  String code,  String date,  String reason, @JsonKey(name: 'has_attachment')  bool hasAttachment, @JsonKey(name: 'attachment_name')  String? attachmentName, @JsonKey(name: 'submitted_at')  String? submittedAt,  bool unconfirmed)?  $default,) {final _that = this;
switch (_that) {
case _LateArrivalNoticeModel() when $default != null:
return $default(_that.id,_that.code,_that.date,_that.reason,_that.hasAttachment,_that.attachmentName,_that.submittedAt,_that.unconfirmed);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LateArrivalNoticeModel implements LateArrivalNoticeModel {
  const _LateArrivalNoticeModel({required this.id, this.code = 'IDT', required this.date, required this.reason, @JsonKey(name: 'has_attachment') this.hasAttachment = false, @JsonKey(name: 'attachment_name') this.attachmentName, @JsonKey(name: 'submitted_at') this.submittedAt, this.unconfirmed = false});
  factory _LateArrivalNoticeModel.fromJson(Map<String, dynamic> json) => _$LateArrivalNoticeModelFromJson(json);

@override final  int id;
@override@JsonKey() final  String code;
@override final  String date;
@override final  String reason;
@override@JsonKey(name: 'has_attachment') final  bool hasAttachment;
@override@JsonKey(name: 'attachment_name') final  String? attachmentName;
@override@JsonKey(name: 'submitted_at') final  String? submittedAt;
@override@JsonKey() final  bool unconfirmed;

/// Create a copy of LateArrivalNoticeModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LateArrivalNoticeModelCopyWith<_LateArrivalNoticeModel> get copyWith => __$LateArrivalNoticeModelCopyWithImpl<_LateArrivalNoticeModel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LateArrivalNoticeModelToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LateArrivalNoticeModel&&(identical(other.id, id) || other.id == id)&&(identical(other.code, code) || other.code == code)&&(identical(other.date, date) || other.date == date)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.hasAttachment, hasAttachment) || other.hasAttachment == hasAttachment)&&(identical(other.attachmentName, attachmentName) || other.attachmentName == attachmentName)&&(identical(other.submittedAt, submittedAt) || other.submittedAt == submittedAt)&&(identical(other.unconfirmed, unconfirmed) || other.unconfirmed == unconfirmed));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,code,date,reason,hasAttachment,attachmentName,submittedAt,unconfirmed);

@override
String toString() {
  return 'LateArrivalNoticeModel(id: $id, code: $code, date: $date, reason: $reason, hasAttachment: $hasAttachment, attachmentName: $attachmentName, submittedAt: $submittedAt, unconfirmed: $unconfirmed)';
}


}

/// @nodoc
abstract mixin class _$LateArrivalNoticeModelCopyWith<$Res> implements $LateArrivalNoticeModelCopyWith<$Res> {
  factory _$LateArrivalNoticeModelCopyWith(_LateArrivalNoticeModel value, $Res Function(_LateArrivalNoticeModel) _then) = __$LateArrivalNoticeModelCopyWithImpl;
@override @useResult
$Res call({
 int id, String code, String date, String reason,@JsonKey(name: 'has_attachment') bool hasAttachment,@JsonKey(name: 'attachment_name') String? attachmentName,@JsonKey(name: 'submitted_at') String? submittedAt, bool unconfirmed
});




}
/// @nodoc
class __$LateArrivalNoticeModelCopyWithImpl<$Res>
    implements _$LateArrivalNoticeModelCopyWith<$Res> {
  __$LateArrivalNoticeModelCopyWithImpl(this._self, this._then);

  final _LateArrivalNoticeModel _self;
  final $Res Function(_LateArrivalNoticeModel) _then;

/// Create a copy of LateArrivalNoticeModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? code = null,Object? date = null,Object? reason = null,Object? hasAttachment = null,Object? attachmentName = freezed,Object? submittedAt = freezed,Object? unconfirmed = null,}) {
  return _then(_LateArrivalNoticeModel(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,hasAttachment: null == hasAttachment ? _self.hasAttachment : hasAttachment // ignore: cast_nullable_to_non_nullable
as bool,attachmentName: freezed == attachmentName ? _self.attachmentName : attachmentName // ignore: cast_nullable_to_non_nullable
as String?,submittedAt: freezed == submittedAt ? _self.submittedAt : submittedAt // ignore: cast_nullable_to_non_nullable
as String?,unconfirmed: null == unconfirmed ? _self.unconfirmed : unconfirmed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$LateArrivalPaginationModel {

@JsonKey(name: 'current_page') int get currentPage;@JsonKey(name: 'per_page') int get perPage; int get total;@JsonKey(name: 'last_page') int get lastPage;@JsonKey(name: 'has_more') bool get hasMore;
/// Create a copy of LateArrivalPaginationModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LateArrivalPaginationModelCopyWith<LateArrivalPaginationModel> get copyWith => _$LateArrivalPaginationModelCopyWithImpl<LateArrivalPaginationModel>(this as LateArrivalPaginationModel, _$identity);

  /// Serializes this LateArrivalPaginationModel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LateArrivalPaginationModel&&(identical(other.currentPage, currentPage) || other.currentPage == currentPage)&&(identical(other.perPage, perPage) || other.perPage == perPage)&&(identical(other.total, total) || other.total == total)&&(identical(other.lastPage, lastPage) || other.lastPage == lastPage)&&(identical(other.hasMore, hasMore) || other.hasMore == hasMore));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,currentPage,perPage,total,lastPage,hasMore);

@override
String toString() {
  return 'LateArrivalPaginationModel(currentPage: $currentPage, perPage: $perPage, total: $total, lastPage: $lastPage, hasMore: $hasMore)';
}


}

/// @nodoc
abstract mixin class $LateArrivalPaginationModelCopyWith<$Res>  {
  factory $LateArrivalPaginationModelCopyWith(LateArrivalPaginationModel value, $Res Function(LateArrivalPaginationModel) _then) = _$LateArrivalPaginationModelCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'current_page') int currentPage,@JsonKey(name: 'per_page') int perPage, int total,@JsonKey(name: 'last_page') int lastPage,@JsonKey(name: 'has_more') bool hasMore
});




}
/// @nodoc
class _$LateArrivalPaginationModelCopyWithImpl<$Res>
    implements $LateArrivalPaginationModelCopyWith<$Res> {
  _$LateArrivalPaginationModelCopyWithImpl(this._self, this._then);

  final LateArrivalPaginationModel _self;
  final $Res Function(LateArrivalPaginationModel) _then;

/// Create a copy of LateArrivalPaginationModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? currentPage = null,Object? perPage = null,Object? total = null,Object? lastPage = null,Object? hasMore = null,}) {
  return _then(_self.copyWith(
currentPage: null == currentPage ? _self.currentPage : currentPage // ignore: cast_nullable_to_non_nullable
as int,perPage: null == perPage ? _self.perPage : perPage // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,lastPage: null == lastPage ? _self.lastPage : lastPage // ignore: cast_nullable_to_non_nullable
as int,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [LateArrivalPaginationModel].
extension LateArrivalPaginationModelPatterns on LateArrivalPaginationModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LateArrivalPaginationModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LateArrivalPaginationModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LateArrivalPaginationModel value)  $default,){
final _that = this;
switch (_that) {
case _LateArrivalPaginationModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LateArrivalPaginationModel value)?  $default,){
final _that = this;
switch (_that) {
case _LateArrivalPaginationModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'current_page')  int currentPage, @JsonKey(name: 'per_page')  int perPage,  int total, @JsonKey(name: 'last_page')  int lastPage, @JsonKey(name: 'has_more')  bool hasMore)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LateArrivalPaginationModel() when $default != null:
return $default(_that.currentPage,_that.perPage,_that.total,_that.lastPage,_that.hasMore);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'current_page')  int currentPage, @JsonKey(name: 'per_page')  int perPage,  int total, @JsonKey(name: 'last_page')  int lastPage, @JsonKey(name: 'has_more')  bool hasMore)  $default,) {final _that = this;
switch (_that) {
case _LateArrivalPaginationModel():
return $default(_that.currentPage,_that.perPage,_that.total,_that.lastPage,_that.hasMore);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'current_page')  int currentPage, @JsonKey(name: 'per_page')  int perPage,  int total, @JsonKey(name: 'last_page')  int lastPage, @JsonKey(name: 'has_more')  bool hasMore)?  $default,) {final _that = this;
switch (_that) {
case _LateArrivalPaginationModel() when $default != null:
return $default(_that.currentPage,_that.perPage,_that.total,_that.lastPage,_that.hasMore);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LateArrivalPaginationModel implements LateArrivalPaginationModel {
  const _LateArrivalPaginationModel({@JsonKey(name: 'current_page') this.currentPage = 1, @JsonKey(name: 'per_page') this.perPage = 15, this.total = 0, @JsonKey(name: 'last_page') this.lastPage = 1, @JsonKey(name: 'has_more') this.hasMore = false});
  factory _LateArrivalPaginationModel.fromJson(Map<String, dynamic> json) => _$LateArrivalPaginationModelFromJson(json);

@override@JsonKey(name: 'current_page') final  int currentPage;
@override@JsonKey(name: 'per_page') final  int perPage;
@override@JsonKey() final  int total;
@override@JsonKey(name: 'last_page') final  int lastPage;
@override@JsonKey(name: 'has_more') final  bool hasMore;

/// Create a copy of LateArrivalPaginationModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LateArrivalPaginationModelCopyWith<_LateArrivalPaginationModel> get copyWith => __$LateArrivalPaginationModelCopyWithImpl<_LateArrivalPaginationModel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LateArrivalPaginationModelToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LateArrivalPaginationModel&&(identical(other.currentPage, currentPage) || other.currentPage == currentPage)&&(identical(other.perPage, perPage) || other.perPage == perPage)&&(identical(other.total, total) || other.total == total)&&(identical(other.lastPage, lastPage) || other.lastPage == lastPage)&&(identical(other.hasMore, hasMore) || other.hasMore == hasMore));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,currentPage,perPage,total,lastPage,hasMore);

@override
String toString() {
  return 'LateArrivalPaginationModel(currentPage: $currentPage, perPage: $perPage, total: $total, lastPage: $lastPage, hasMore: $hasMore)';
}


}

/// @nodoc
abstract mixin class _$LateArrivalPaginationModelCopyWith<$Res> implements $LateArrivalPaginationModelCopyWith<$Res> {
  factory _$LateArrivalPaginationModelCopyWith(_LateArrivalPaginationModel value, $Res Function(_LateArrivalPaginationModel) _then) = __$LateArrivalPaginationModelCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'current_page') int currentPage,@JsonKey(name: 'per_page') int perPage, int total,@JsonKey(name: 'last_page') int lastPage,@JsonKey(name: 'has_more') bool hasMore
});




}
/// @nodoc
class __$LateArrivalPaginationModelCopyWithImpl<$Res>
    implements _$LateArrivalPaginationModelCopyWith<$Res> {
  __$LateArrivalPaginationModelCopyWithImpl(this._self, this._then);

  final _LateArrivalPaginationModel _self;
  final $Res Function(_LateArrivalPaginationModel) _then;

/// Create a copy of LateArrivalPaginationModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? currentPage = null,Object? perPage = null,Object? total = null,Object? lastPage = null,Object? hasMore = null,}) {
  return _then(_LateArrivalPaginationModel(
currentPage: null == currentPage ? _self.currentPage : currentPage // ignore: cast_nullable_to_non_nullable
as int,perPage: null == perPage ? _self.perPage : perPage // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,lastPage: null == lastPage ? _self.lastPage : lastPage // ignore: cast_nullable_to_non_nullable
as int,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$LateArrivalListModel {

 List<LateArrivalNoticeModel> get items; LateArrivalPaginationModel get pagination;
/// Create a copy of LateArrivalListModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LateArrivalListModelCopyWith<LateArrivalListModel> get copyWith => _$LateArrivalListModelCopyWithImpl<LateArrivalListModel>(this as LateArrivalListModel, _$identity);

  /// Serializes this LateArrivalListModel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LateArrivalListModel&&const DeepCollectionEquality().equals(other.items, items)&&(identical(other.pagination, pagination) || other.pagination == pagination));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(items),pagination);

@override
String toString() {
  return 'LateArrivalListModel(items: $items, pagination: $pagination)';
}


}

/// @nodoc
abstract mixin class $LateArrivalListModelCopyWith<$Res>  {
  factory $LateArrivalListModelCopyWith(LateArrivalListModel value, $Res Function(LateArrivalListModel) _then) = _$LateArrivalListModelCopyWithImpl;
@useResult
$Res call({
 List<LateArrivalNoticeModel> items, LateArrivalPaginationModel pagination
});


$LateArrivalPaginationModelCopyWith<$Res> get pagination;

}
/// @nodoc
class _$LateArrivalListModelCopyWithImpl<$Res>
    implements $LateArrivalListModelCopyWith<$Res> {
  _$LateArrivalListModelCopyWithImpl(this._self, this._then);

  final LateArrivalListModel _self;
  final $Res Function(LateArrivalListModel) _then;

/// Create a copy of LateArrivalListModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? items = null,Object? pagination = null,}) {
  return _then(_self.copyWith(
items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<LateArrivalNoticeModel>,pagination: null == pagination ? _self.pagination : pagination // ignore: cast_nullable_to_non_nullable
as LateArrivalPaginationModel,
  ));
}
/// Create a copy of LateArrivalListModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LateArrivalPaginationModelCopyWith<$Res> get pagination {
  
  return $LateArrivalPaginationModelCopyWith<$Res>(_self.pagination, (value) {
    return _then(_self.copyWith(pagination: value));
  });
}
}


/// Adds pattern-matching-related methods to [LateArrivalListModel].
extension LateArrivalListModelPatterns on LateArrivalListModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LateArrivalListModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LateArrivalListModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LateArrivalListModel value)  $default,){
final _that = this;
switch (_that) {
case _LateArrivalListModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LateArrivalListModel value)?  $default,){
final _that = this;
switch (_that) {
case _LateArrivalListModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<LateArrivalNoticeModel> items,  LateArrivalPaginationModel pagination)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LateArrivalListModel() when $default != null:
return $default(_that.items,_that.pagination);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<LateArrivalNoticeModel> items,  LateArrivalPaginationModel pagination)  $default,) {final _that = this;
switch (_that) {
case _LateArrivalListModel():
return $default(_that.items,_that.pagination);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<LateArrivalNoticeModel> items,  LateArrivalPaginationModel pagination)?  $default,) {final _that = this;
switch (_that) {
case _LateArrivalListModel() when $default != null:
return $default(_that.items,_that.pagination);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LateArrivalListModel implements LateArrivalListModel {
  const _LateArrivalListModel({final  List<LateArrivalNoticeModel> items = const <LateArrivalNoticeModel>[], required this.pagination}): _items = items;
  factory _LateArrivalListModel.fromJson(Map<String, dynamic> json) => _$LateArrivalListModelFromJson(json);

 final  List<LateArrivalNoticeModel> _items;
@override@JsonKey() List<LateArrivalNoticeModel> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override final  LateArrivalPaginationModel pagination;

/// Create a copy of LateArrivalListModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LateArrivalListModelCopyWith<_LateArrivalListModel> get copyWith => __$LateArrivalListModelCopyWithImpl<_LateArrivalListModel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LateArrivalListModelToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LateArrivalListModel&&const DeepCollectionEquality().equals(other._items, _items)&&(identical(other.pagination, pagination) || other.pagination == pagination));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_items),pagination);

@override
String toString() {
  return 'LateArrivalListModel(items: $items, pagination: $pagination)';
}


}

/// @nodoc
abstract mixin class _$LateArrivalListModelCopyWith<$Res> implements $LateArrivalListModelCopyWith<$Res> {
  factory _$LateArrivalListModelCopyWith(_LateArrivalListModel value, $Res Function(_LateArrivalListModel) _then) = __$LateArrivalListModelCopyWithImpl;
@override @useResult
$Res call({
 List<LateArrivalNoticeModel> items, LateArrivalPaginationModel pagination
});


@override $LateArrivalPaginationModelCopyWith<$Res> get pagination;

}
/// @nodoc
class __$LateArrivalListModelCopyWithImpl<$Res>
    implements _$LateArrivalListModelCopyWith<$Res> {
  __$LateArrivalListModelCopyWithImpl(this._self, this._then);

  final _LateArrivalListModel _self;
  final $Res Function(_LateArrivalListModel) _then;

/// Create a copy of LateArrivalListModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? items = null,Object? pagination = null,}) {
  return _then(_LateArrivalListModel(
items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<LateArrivalNoticeModel>,pagination: null == pagination ? _self.pagination : pagination // ignore: cast_nullable_to_non_nullable
as LateArrivalPaginationModel,
  ));
}

/// Create a copy of LateArrivalListModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LateArrivalPaginationModelCopyWith<$Res> get pagination {
  
  return $LateArrivalPaginationModelCopyWith<$Res>(_self.pagination, (value) {
    return _then(_self.copyWith(pagination: value));
  });
}
}


/// @nodoc
mixin _$LateArrivalListEnvelope {

 LateArrivalListModel get data;
/// Create a copy of LateArrivalListEnvelope
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LateArrivalListEnvelopeCopyWith<LateArrivalListEnvelope> get copyWith => _$LateArrivalListEnvelopeCopyWithImpl<LateArrivalListEnvelope>(this as LateArrivalListEnvelope, _$identity);

  /// Serializes this LateArrivalListEnvelope to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LateArrivalListEnvelope&&(identical(other.data, data) || other.data == data));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,data);

@override
String toString() {
  return 'LateArrivalListEnvelope(data: $data)';
}


}

/// @nodoc
abstract mixin class $LateArrivalListEnvelopeCopyWith<$Res>  {
  factory $LateArrivalListEnvelopeCopyWith(LateArrivalListEnvelope value, $Res Function(LateArrivalListEnvelope) _then) = _$LateArrivalListEnvelopeCopyWithImpl;
@useResult
$Res call({
 LateArrivalListModel data
});


$LateArrivalListModelCopyWith<$Res> get data;

}
/// @nodoc
class _$LateArrivalListEnvelopeCopyWithImpl<$Res>
    implements $LateArrivalListEnvelopeCopyWith<$Res> {
  _$LateArrivalListEnvelopeCopyWithImpl(this._self, this._then);

  final LateArrivalListEnvelope _self;
  final $Res Function(LateArrivalListEnvelope) _then;

/// Create a copy of LateArrivalListEnvelope
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? data = null,}) {
  return _then(_self.copyWith(
data: null == data ? _self.data : data // ignore: cast_nullable_to_non_nullable
as LateArrivalListModel,
  ));
}
/// Create a copy of LateArrivalListEnvelope
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LateArrivalListModelCopyWith<$Res> get data {
  
  return $LateArrivalListModelCopyWith<$Res>(_self.data, (value) {
    return _then(_self.copyWith(data: value));
  });
}
}


/// Adds pattern-matching-related methods to [LateArrivalListEnvelope].
extension LateArrivalListEnvelopePatterns on LateArrivalListEnvelope {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LateArrivalListEnvelope value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LateArrivalListEnvelope() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LateArrivalListEnvelope value)  $default,){
final _that = this;
switch (_that) {
case _LateArrivalListEnvelope():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LateArrivalListEnvelope value)?  $default,){
final _that = this;
switch (_that) {
case _LateArrivalListEnvelope() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( LateArrivalListModel data)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LateArrivalListEnvelope() when $default != null:
return $default(_that.data);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( LateArrivalListModel data)  $default,) {final _that = this;
switch (_that) {
case _LateArrivalListEnvelope():
return $default(_that.data);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( LateArrivalListModel data)?  $default,) {final _that = this;
switch (_that) {
case _LateArrivalListEnvelope() when $default != null:
return $default(_that.data);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LateArrivalListEnvelope implements LateArrivalListEnvelope {
  const _LateArrivalListEnvelope({required this.data});
  factory _LateArrivalListEnvelope.fromJson(Map<String, dynamic> json) => _$LateArrivalListEnvelopeFromJson(json);

@override final  LateArrivalListModel data;

/// Create a copy of LateArrivalListEnvelope
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LateArrivalListEnvelopeCopyWith<_LateArrivalListEnvelope> get copyWith => __$LateArrivalListEnvelopeCopyWithImpl<_LateArrivalListEnvelope>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LateArrivalListEnvelopeToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LateArrivalListEnvelope&&(identical(other.data, data) || other.data == data));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,data);

@override
String toString() {
  return 'LateArrivalListEnvelope(data: $data)';
}


}

/// @nodoc
abstract mixin class _$LateArrivalListEnvelopeCopyWith<$Res> implements $LateArrivalListEnvelopeCopyWith<$Res> {
  factory _$LateArrivalListEnvelopeCopyWith(_LateArrivalListEnvelope value, $Res Function(_LateArrivalListEnvelope) _then) = __$LateArrivalListEnvelopeCopyWithImpl;
@override @useResult
$Res call({
 LateArrivalListModel data
});


@override $LateArrivalListModelCopyWith<$Res> get data;

}
/// @nodoc
class __$LateArrivalListEnvelopeCopyWithImpl<$Res>
    implements _$LateArrivalListEnvelopeCopyWith<$Res> {
  __$LateArrivalListEnvelopeCopyWithImpl(this._self, this._then);

  final _LateArrivalListEnvelope _self;
  final $Res Function(_LateArrivalListEnvelope) _then;

/// Create a copy of LateArrivalListEnvelope
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? data = null,}) {
  return _then(_LateArrivalListEnvelope(
data: null == data ? _self.data : data // ignore: cast_nullable_to_non_nullable
as LateArrivalListModel,
  ));
}

/// Create a copy of LateArrivalListEnvelope
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LateArrivalListModelCopyWith<$Res> get data {
  
  return $LateArrivalListModelCopyWith<$Res>(_self.data, (value) {
    return _then(_self.copyWith(data: value));
  });
}
}


/// @nodoc
mixin _$LateArrivalNoticeEnvelope {

 String? get message; LateArrivalNoticeModel get data;
/// Create a copy of LateArrivalNoticeEnvelope
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LateArrivalNoticeEnvelopeCopyWith<LateArrivalNoticeEnvelope> get copyWith => _$LateArrivalNoticeEnvelopeCopyWithImpl<LateArrivalNoticeEnvelope>(this as LateArrivalNoticeEnvelope, _$identity);

  /// Serializes this LateArrivalNoticeEnvelope to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LateArrivalNoticeEnvelope&&(identical(other.message, message) || other.message == message)&&(identical(other.data, data) || other.data == data));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,message,data);

@override
String toString() {
  return 'LateArrivalNoticeEnvelope(message: $message, data: $data)';
}


}

/// @nodoc
abstract mixin class $LateArrivalNoticeEnvelopeCopyWith<$Res>  {
  factory $LateArrivalNoticeEnvelopeCopyWith(LateArrivalNoticeEnvelope value, $Res Function(LateArrivalNoticeEnvelope) _then) = _$LateArrivalNoticeEnvelopeCopyWithImpl;
@useResult
$Res call({
 String? message, LateArrivalNoticeModel data
});


$LateArrivalNoticeModelCopyWith<$Res> get data;

}
/// @nodoc
class _$LateArrivalNoticeEnvelopeCopyWithImpl<$Res>
    implements $LateArrivalNoticeEnvelopeCopyWith<$Res> {
  _$LateArrivalNoticeEnvelopeCopyWithImpl(this._self, this._then);

  final LateArrivalNoticeEnvelope _self;
  final $Res Function(LateArrivalNoticeEnvelope) _then;

/// Create a copy of LateArrivalNoticeEnvelope
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? message = freezed,Object? data = null,}) {
  return _then(_self.copyWith(
message: freezed == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String?,data: null == data ? _self.data : data // ignore: cast_nullable_to_non_nullable
as LateArrivalNoticeModel,
  ));
}
/// Create a copy of LateArrivalNoticeEnvelope
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LateArrivalNoticeModelCopyWith<$Res> get data {
  
  return $LateArrivalNoticeModelCopyWith<$Res>(_self.data, (value) {
    return _then(_self.copyWith(data: value));
  });
}
}


/// Adds pattern-matching-related methods to [LateArrivalNoticeEnvelope].
extension LateArrivalNoticeEnvelopePatterns on LateArrivalNoticeEnvelope {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LateArrivalNoticeEnvelope value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LateArrivalNoticeEnvelope() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LateArrivalNoticeEnvelope value)  $default,){
final _that = this;
switch (_that) {
case _LateArrivalNoticeEnvelope():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LateArrivalNoticeEnvelope value)?  $default,){
final _that = this;
switch (_that) {
case _LateArrivalNoticeEnvelope() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? message,  LateArrivalNoticeModel data)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LateArrivalNoticeEnvelope() when $default != null:
return $default(_that.message,_that.data);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? message,  LateArrivalNoticeModel data)  $default,) {final _that = this;
switch (_that) {
case _LateArrivalNoticeEnvelope():
return $default(_that.message,_that.data);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? message,  LateArrivalNoticeModel data)?  $default,) {final _that = this;
switch (_that) {
case _LateArrivalNoticeEnvelope() when $default != null:
return $default(_that.message,_that.data);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LateArrivalNoticeEnvelope implements LateArrivalNoticeEnvelope {
  const _LateArrivalNoticeEnvelope({this.message, required this.data});
  factory _LateArrivalNoticeEnvelope.fromJson(Map<String, dynamic> json) => _$LateArrivalNoticeEnvelopeFromJson(json);

@override final  String? message;
@override final  LateArrivalNoticeModel data;

/// Create a copy of LateArrivalNoticeEnvelope
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LateArrivalNoticeEnvelopeCopyWith<_LateArrivalNoticeEnvelope> get copyWith => __$LateArrivalNoticeEnvelopeCopyWithImpl<_LateArrivalNoticeEnvelope>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LateArrivalNoticeEnvelopeToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LateArrivalNoticeEnvelope&&(identical(other.message, message) || other.message == message)&&(identical(other.data, data) || other.data == data));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,message,data);

@override
String toString() {
  return 'LateArrivalNoticeEnvelope(message: $message, data: $data)';
}


}

/// @nodoc
abstract mixin class _$LateArrivalNoticeEnvelopeCopyWith<$Res> implements $LateArrivalNoticeEnvelopeCopyWith<$Res> {
  factory _$LateArrivalNoticeEnvelopeCopyWith(_LateArrivalNoticeEnvelope value, $Res Function(_LateArrivalNoticeEnvelope) _then) = __$LateArrivalNoticeEnvelopeCopyWithImpl;
@override @useResult
$Res call({
 String? message, LateArrivalNoticeModel data
});


@override $LateArrivalNoticeModelCopyWith<$Res> get data;

}
/// @nodoc
class __$LateArrivalNoticeEnvelopeCopyWithImpl<$Res>
    implements _$LateArrivalNoticeEnvelopeCopyWith<$Res> {
  __$LateArrivalNoticeEnvelopeCopyWithImpl(this._self, this._then);

  final _LateArrivalNoticeEnvelope _self;
  final $Res Function(_LateArrivalNoticeEnvelope) _then;

/// Create a copy of LateArrivalNoticeEnvelope
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? message = freezed,Object? data = null,}) {
  return _then(_LateArrivalNoticeEnvelope(
message: freezed == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String?,data: null == data ? _self.data : data // ignore: cast_nullable_to_non_nullable
as LateArrivalNoticeModel,
  ));
}

/// Create a copy of LateArrivalNoticeEnvelope
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LateArrivalNoticeModelCopyWith<$Res> get data {
  
  return $LateArrivalNoticeModelCopyWith<$Res>(_self.data, (value) {
    return _then(_self.copyWith(data: value));
  });
}
}

// dart format on
