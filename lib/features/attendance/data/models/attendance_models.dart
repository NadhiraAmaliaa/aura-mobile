import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../late_arrival/data/models/late_arrival_models.dart';

part 'attendance_models.freezed.dart';
part 'attendance_models.g.dart';

/// A single attendance record, mirroring the backend `AttendanceResource`.
///
/// Times are `HH:mm` strings; coordinates are nullable strings because the API
/// emits them from a `decimal:7` cast. They are parsed to numbers only where a
/// map needs them (a later slice).
///
/// [id] is null for a history item the backend lists for an elapsed working
/// day without a record (`include_missing=1`): `status` is `not_recorded`
/// ("Tidak Absen") and every time, coordinate and work mode is null. Such an
/// item exists only in the response; stored records always have an id.
@freezed
abstract class AttendanceModel with _$AttendanceModel {
  const factory AttendanceModel({
    int? id,
    @JsonKey(name: 'attendance_date') String? attendanceDate,
    @JsonKey(name: 'check_in_time') String? checkInTime,
    @JsonKey(name: 'check_out_time') String? checkOutTime,
    @JsonKey(name: 'check_in_latitude') String? checkInLatitude,
    @JsonKey(name: 'check_in_longitude') String? checkInLongitude,
    @JsonKey(name: 'check_out_latitude') String? checkOutLatitude,
    @JsonKey(name: 'check_out_longitude') String? checkOutLongitude,
    required String status,
    @JsonKey(name: 'status_label') required String statusLabel,
    @JsonKey(name: 'work_mode') String? workMode,
    @JsonKey(name: 'work_mode_label') String? workModeLabel,
  }) = _AttendanceModel;

  factory AttendanceModel.fromJson(Map<String, dynamic> json) =>
      _$AttendanceModelFromJson(json);
}

/// Configured working hours for a day. Both ends are null on a non-working day.
@freezed
abstract class WorkHoursModel with _$WorkHoursModel {
  const factory WorkHoursModel({String? start, String? end}) = _WorkHoursModel;

  factory WorkHoursModel.fromJson(Map<String, dynamic> json) =>
      _$WorkHoursModelFromJson(json);
}

/// An approved leave covering today, summarised for the dashboard.
@freezed
abstract class TodayLeaveModel with _$TodayLeaveModel {
  const factory TodayLeaveModel({
    required String type,
    @JsonKey(name: 'type_label') required String typeLabel,
  }) = _TodayLeaveModel;

  factory TodayLeaveModel.fromJson(Map<String, dynamic> json) =>
      _$TodayLeaveModelFromJson(json);
}

/// Today's snapshot: working hours plus any record or approved leave.
///
/// [lateArrivalNotice] is today's Izin Datang Terlambat notice, if any. It is
/// cached with the snapshot, so the check-in lock it implies holds offline and
/// across app restarts. A payload from an older backend (or a snapshot cached
/// by an older app build) has no such key and reads as `null`.
@freezed
abstract class AttendanceTodayModel with _$AttendanceTodayModel {
  const factory AttendanceTodayModel({
    required String date,
    @JsonKey(name: 'is_working_day') required bool isWorkingDay,
    @JsonKey(name: 'work_hours') required WorkHoursModel workHours,
    AttendanceModel? attendance,
    TodayLeaveModel? leave,
    @JsonKey(name: 'late_arrival_notice')
    LateArrivalNoticeModel? lateArrivalNotice,
  }) = _AttendanceTodayModel;

  factory AttendanceTodayModel.fromJson(Map<String, dynamic> json) =>
      _$AttendanceTodayModelFromJson(json);
}

/// Monthly attendance recap counts (present / late / permission / sick /
/// dinas / absent) for the selected month.
@freezed
abstract class MonthlySummaryModel with _$MonthlySummaryModel {
  const factory MonthlySummaryModel({
    required String month,
    @Default(0) int hadir,
    @Default(0) int terlambat,
    @Default(0) int izin,
    @Default(0) int sakit,
    @Default(0) int dinas,
    @JsonKey(name: 'tidak_absen') @Default(0) int tidakAbsen,
  }) = _MonthlySummaryModel;

  factory MonthlySummaryModel.fromJson(Map<String, dynamic> json) =>
      _$MonthlySummaryModelFromJson(json);
}

/// The full attendance dashboard payload.
@freezed
abstract class AttendanceDashboardModel with _$AttendanceDashboardModel {
  const factory AttendanceDashboardModel({
    required AttendanceTodayModel today,
    required MonthlySummaryModel summary,
  }) = _AttendanceDashboardModel;

  factory AttendanceDashboardModel.fromJson(Map<String, dynamic> json) =>
      _$AttendanceDashboardModelFromJson(json);
}

/// Envelope for `GET /attendance/dashboard`, which wraps the payload in `data`.
@freezed
abstract class AttendanceDashboardEnvelope with _$AttendanceDashboardEnvelope {
  const factory AttendanceDashboardEnvelope({
    required AttendanceDashboardModel data,
  }) = _AttendanceDashboardEnvelope;

  factory AttendanceDashboardEnvelope.fromJson(Map<String, dynamic> json) =>
      _$AttendanceDashboardEnvelopeFromJson(json);
}

/// Pagination metadata for a page of attendance history.
@freezed
abstract class PaginationModel with _$PaginationModel {
  const factory PaginationModel({
    @JsonKey(name: 'current_page') @Default(1) int currentPage,
    @JsonKey(name: 'per_page') @Default(15) int perPage,
    @Default(0) int total,
    @JsonKey(name: 'last_page') @Default(1) int lastPage,
    @JsonKey(name: 'has_more') @Default(false) bool hasMore,
  }) = _PaginationModel;

  factory PaginationModel.fromJson(Map<String, dynamic> json) =>
      _$PaginationModelFromJson(json);
}

/// One page of attendance history: the records plus pagination metadata.
@freezed
abstract class AttendanceHistoryModel with _$AttendanceHistoryModel {
  const factory AttendanceHistoryModel({
    @Default(<AttendanceModel>[]) List<AttendanceModel> items,
    required PaginationModel pagination,
  }) = _AttendanceHistoryModel;

  factory AttendanceHistoryModel.fromJson(Map<String, dynamic> json) =>
      _$AttendanceHistoryModelFromJson(json);
}

/// Envelope for `GET /attendance/history`, wrapping the page in `data`.
@freezed
abstract class AttendanceHistoryEnvelope with _$AttendanceHistoryEnvelope {
  const factory AttendanceHistoryEnvelope({
    required AttendanceHistoryModel data,
  }) = _AttendanceHistoryEnvelope;

  factory AttendanceHistoryEnvelope.fromJson(Map<String, dynamic> json) =>
      _$AttendanceHistoryEnvelopeFromJson(json);
}

/// Envelope for a mutation that returns the affected record, e.g.
/// `POST /attendance/check-in` -> `{message, data: <attendance>}`.
@freezed
abstract class AttendanceMutationEnvelope with _$AttendanceMutationEnvelope {
  const factory AttendanceMutationEnvelope({
    required String message,
    required AttendanceModel data,
  }) = _AttendanceMutationEnvelope;

  factory AttendanceMutationEnvelope.fromJson(Map<String, dynamic> json) =>
      _$AttendanceMutationEnvelopeFromJson(json);
}

/// An active office attendance location (WFO geofence centre), mirroring the
/// backend `AttendanceLocationResource`.
///
/// Coordinates are numbers (not the record's `decimal:7` strings) so they can
/// feed a map SDK later; [radius] is in metres. Used for client-side WFO
/// pre-validation — the server remains authoritative.
@freezed
abstract class AttendanceLocationModel with _$AttendanceLocationModel {
  const factory AttendanceLocationModel({
    required int id,
    required String name,
    required double latitude,
    required double longitude,
    required int radius,
  }) = _AttendanceLocationModel;

  factory AttendanceLocationModel.fromJson(Map<String, dynamic> json) =>
      _$AttendanceLocationModelFromJson(json);
}

/// Envelope for `GET /attendance/locations`, wrapping the list in `data`.
@freezed
abstract class AttendanceLocationsEnvelope with _$AttendanceLocationsEnvelope {
  const factory AttendanceLocationsEnvelope({
    @Default(<AttendanceLocationModel>[]) List<AttendanceLocationModel> data,
  }) = _AttendanceLocationsEnvelope;

  factory AttendanceLocationsEnvelope.fromJson(Map<String, dynamic> json) =>
      _$AttendanceLocationsEnvelopeFromJson(json);
}
