// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'late_arrival_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_LateArrivalNoticeModel _$LateArrivalNoticeModelFromJson(
  Map<String, dynamic> json,
) => _LateArrivalNoticeModel(
  id: (json['id'] as num).toInt(),
  code: json['code'] as String? ?? 'IDT',
  date: json['date'] as String,
  reason: json['reason'] as String,
  hasAttachment: json['has_attachment'] as bool? ?? false,
  attachmentName: json['attachment_name'] as String?,
  submittedAt: json['submitted_at'] as String?,
  unconfirmed: json['unconfirmed'] as bool? ?? false,
);

Map<String, dynamic> _$LateArrivalNoticeModelToJson(
  _LateArrivalNoticeModel instance,
) => <String, dynamic>{
  'id': instance.id,
  'code': instance.code,
  'date': instance.date,
  'reason': instance.reason,
  'has_attachment': instance.hasAttachment,
  'attachment_name': instance.attachmentName,
  'submitted_at': instance.submittedAt,
  'unconfirmed': instance.unconfirmed,
};

_LateArrivalPaginationModel _$LateArrivalPaginationModelFromJson(
  Map<String, dynamic> json,
) => _LateArrivalPaginationModel(
  currentPage: (json['current_page'] as num?)?.toInt() ?? 1,
  perPage: (json['per_page'] as num?)?.toInt() ?? 15,
  total: (json['total'] as num?)?.toInt() ?? 0,
  lastPage: (json['last_page'] as num?)?.toInt() ?? 1,
  hasMore: json['has_more'] as bool? ?? false,
);

Map<String, dynamic> _$LateArrivalPaginationModelToJson(
  _LateArrivalPaginationModel instance,
) => <String, dynamic>{
  'current_page': instance.currentPage,
  'per_page': instance.perPage,
  'total': instance.total,
  'last_page': instance.lastPage,
  'has_more': instance.hasMore,
};

_LateArrivalListModel _$LateArrivalListModelFromJson(
  Map<String, dynamic> json,
) => _LateArrivalListModel(
  items:
      (json['items'] as List<dynamic>?)
          ?.map(
            (e) => LateArrivalNoticeModel.fromJson(e as Map<String, dynamic>),
          )
          .toList() ??
      const <LateArrivalNoticeModel>[],
  pagination: LateArrivalPaginationModel.fromJson(
    json['pagination'] as Map<String, dynamic>,
  ),
);

Map<String, dynamic> _$LateArrivalListModelToJson(
  _LateArrivalListModel instance,
) => <String, dynamic>{
  'items': instance.items,
  'pagination': instance.pagination,
};

_LateArrivalListEnvelope _$LateArrivalListEnvelopeFromJson(
  Map<String, dynamic> json,
) => _LateArrivalListEnvelope(
  data: LateArrivalListModel.fromJson(json['data'] as Map<String, dynamic>),
);

Map<String, dynamic> _$LateArrivalListEnvelopeToJson(
  _LateArrivalListEnvelope instance,
) => <String, dynamic>{'data': instance.data};

_LateArrivalNoticeEnvelope _$LateArrivalNoticeEnvelopeFromJson(
  Map<String, dynamic> json,
) => _LateArrivalNoticeEnvelope(
  message: json['message'] as String?,
  data: LateArrivalNoticeModel.fromJson(json['data'] as Map<String, dynamic>),
);

Map<String, dynamic> _$LateArrivalNoticeEnvelopeToJson(
  _LateArrivalNoticeEnvelope instance,
) => <String, dynamic>{'message': instance.message, 'data': instance.data};
