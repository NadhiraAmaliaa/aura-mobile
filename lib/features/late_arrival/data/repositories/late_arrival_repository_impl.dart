import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

import '../../../../core/error/app_exception.dart';
import '../../../../core/files/file_download_service.dart';
import '../../../../core/network/api_result.dart';
import '../../../../core/network/dio_error_mapper.dart';
import '../../../../core/observability/error_reporter.dart';
import '../datasources/late_arrival_api.dart';
import '../models/late_arrival_models.dart';
import '../models/late_arrival_submission.dart';
import 'late_arrival_repository.dart';

/// Network-backed [LateArrivalRepository]. Unwraps the `data` envelope and maps
/// all transport errors to typed [AppException]s, like the leave repository.
///
/// Submissions use [uploadApi] when given: a client with the longer upload
/// timeouts (see `lateArrivalUploadDio`). Everything else uses [_api].
class LateArrivalRepositoryImpl implements LateArrivalRepository {
  LateArrivalRepositoryImpl(
    this._api,
    this._downloads, {
    LateArrivalApi? uploadApi,
  }) : _uploadApi = uploadApi ?? _api;

  final LateArrivalApi _api;
  final LateArrivalApi _uploadApi;
  final FileDownloadService _downloads;

  @override
  Future<ApiResult<LateArrivalListModel>> list({
    int? page,
    int? perPage,
  }) async {
    try {
      final response = await _api.list(page, perPage);
      return Success(response.data);
    } on DioException catch (e) {
      return Failure(mapDioException(e));
    } catch (e, stackTrace) {
      return Failure(reportUnexpectedError(e, stackTrace));
    }
  }

  @override
  Future<ApiResult<LateArrivalNoticeModel>> submit(
    LateArrivalSubmission submission,
  ) async {
    try {
      final response = await _uploadApi.create(
        reason: submission.reason,
        attachment: submission.attachment,
      );
      return Success(response.data);
    } on DioException catch (e) {
      return Failure(mapDioException(e));
    } catch (e, stackTrace) {
      return Failure(reportUnexpectedError(e, stackTrace));
    }
  }

  @override
  Future<ApiResult<void>> openAttachment(LateArrivalNoticeModel notice) async {
    if (!notice.hasAttachment) {
      return Failure(
        const FileOpenException(message: 'Lampiran tidak tersedia.'),
      );
    }
    try {
      await _downloads.downloadAndOpen(
        url: '/late-arrival-notices/${notice.id}/attachment',
        fileName: _attachmentFileName(notice),
      );
      return const Success<void>(null);
    } on AppException catch (e) {
      return Failure(e);
    } on DioException catch (e) {
      return Failure(mapDioException(e));
    } catch (e, stackTrace) {
      return Failure(reportUnexpectedError(e, stackTrace));
    }
  }

  /// A stable local file name that keeps the original extension.
  String _attachmentFileName(LateArrivalNoticeModel notice) {
    final extension = p.extension(notice.attachmentName ?? '');
    return 'lampiran-idt-${notice.id}$extension';
  }
}
