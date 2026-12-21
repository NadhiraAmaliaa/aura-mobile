import 'package:freezed_annotation/freezed_annotation.dart';

part 'late_arrival_models.freezed.dart';
part 'late_arrival_models.g.dart';

/// An Izin Datang Terlambat (IDT) notice, mirroring the backend
/// `LateArrivalNoticeResource`.
///
/// [date] is the backend's `yyyy-MM-dd` business date. [submittedAt] is the
/// submission time as ISO-8601 with the server offset (second precision); the
/// offline check-in lock compares captures against it, so a capture made
/// before the notice (same second included) is never locked. The attachment
/// is never exposed by URL: it is downloaded through the authorized endpoint.
///
/// [unconfirmed] is device-only (the backend never sends it): it marks a
/// provisional notice written when a submission may have reached the server
/// but its outcome could not be confirmed (no connection). It still locks
/// check-in locally, but it is never kept against a server snapshot and a new
/// submission is allowed; see `keepKnownLateArrivalNotice`.
@freezed
abstract class LateArrivalNoticeModel with _$LateArrivalNoticeModel {
  const factory LateArrivalNoticeModel({
    required int id,
    @Default('IDT') String code,
    required String date,
    required String reason,
    @JsonKey(name: 'has_attachment') @Default(false) bool hasAttachment,
    @JsonKey(name: 'attachment_name') String? attachmentName,
    @JsonKey(name: 'submitted_at') String? submittedAt,
    @Default(false) bool unconfirmed,
  }) = _LateArrivalNoticeModel;

  factory LateArrivalNoticeModel.fromJson(Map<String, dynamic> json) =>
      _$LateArrivalNoticeModelFromJson(json);
}

/// Pagination metadata for a page of the intern's notices.
@freezed
abstract class LateArrivalPaginationModel with _$LateArrivalPaginationModel {
  const factory LateArrivalPaginationModel({
    @JsonKey(name: 'current_page') @Default(1) int currentPage,
    @JsonKey(name: 'per_page') @Default(15) int perPage,
    @Default(0) int total,
    @JsonKey(name: 'last_page') @Default(1) int lastPage,
    @JsonKey(name: 'has_more') @Default(false) bool hasMore,
  }) = _LateArrivalPaginationModel;

  factory LateArrivalPaginationModel.fromJson(Map<String, dynamic> json) =>
      _$LateArrivalPaginationModelFromJson(json);
}

/// One page of the intern's own notices, newest first.
@freezed
abstract class LateArrivalListModel with _$LateArrivalListModel {
  const factory LateArrivalListModel({
    @Default(<LateArrivalNoticeModel>[]) List<LateArrivalNoticeModel> items,
    required LateArrivalPaginationModel pagination,
  }) = _LateArrivalListModel;

  factory LateArrivalListModel.fromJson(Map<String, dynamic> json) =>
      _$LateArrivalListModelFromJson(json);
}

/// Envelope for `GET /late-arrival-notices`, wrapping the page in `data`.
@freezed
abstract class LateArrivalListEnvelope with _$LateArrivalListEnvelope {
  const factory LateArrivalListEnvelope({required LateArrivalListModel data}) =
      _LateArrivalListEnvelope;

  factory LateArrivalListEnvelope.fromJson(Map<String, dynamic> json) =>
      _$LateArrivalListEnvelopeFromJson(json);
}

/// Envelope for `POST /late-arrival-notices` -> `{message, data: <notice>}`.
@freezed
abstract class LateArrivalNoticeEnvelope with _$LateArrivalNoticeEnvelope {
  const factory LateArrivalNoticeEnvelope({
    String? message,
    required LateArrivalNoticeModel data,
  }) = _LateArrivalNoticeEnvelope;

  factory LateArrivalNoticeEnvelope.fromJson(Map<String, dynamic> json) =>
      _$LateArrivalNoticeEnvelopeFromJson(json);
}
