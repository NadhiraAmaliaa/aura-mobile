import '../../../../core/network/api_result.dart';
import '../models/late_arrival_models.dart';
import '../models/late_arrival_submission.dart';

/// Izin Datang Terlambat data access, returning typed [ApiResult]s.
abstract interface class LateArrivalRepository {
  /// A page of the intern's own notices, newest first.
  Future<ApiResult<LateArrivalListModel>> list({int? page, int? perPage});

  /// Submits today's notice.
  Future<ApiResult<LateArrivalNoticeModel>> submit(
    LateArrivalSubmission submission,
  );

  /// Downloads the notice's attachment through the authorized endpoint and
  /// opens it with the device viewer.
  Future<ApiResult<void>> openAttachment(LateArrivalNoticeModel notice);
}
