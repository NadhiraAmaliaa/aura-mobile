// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'university_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_University _$UniversityFromJson(Map<String, dynamic> json) => _University(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  identifierLabel: json['identifier_label'] as String?,
);

Map<String, dynamic> _$UniversityToJson(_University instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'identifier_label': instance.identifierLabel,
    };
