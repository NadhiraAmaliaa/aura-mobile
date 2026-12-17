import 'dart:io';

import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/files/file_download_service.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/features/late_arrival/data/datasources/late_arrival_api.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_models.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_submission.dart';
import 'package:aura_mobile/features/late_arrival/data/repositories/late_arrival_repository_impl.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const _notice = LateArrivalNoticeModel(
  id: 9,
  date: '2026-07-12',
  reason: 'Ban motor bocor di jalan.',
  hasAttachment: true,
  attachmentName: 'surat dokter.pdf',
);

/// An API whose create call returns [createResult] or throws [createError].
class _FakeApi implements LateArrivalApi {
  _FakeApi({this.createError});

  final DioException? createError;
  String? sentReason;
  File? sentAttachment;

  @override
  Future<LateArrivalNoticeEnvelope> create({
    required String reason,
    File? attachment,
  }) async {
    sentReason = reason;
    sentAttachment = attachment;
    final error = createError;
    if (error != null) throw error;
    return const LateArrivalNoticeEnvelope(message: 'ok', data: _notice);
  }

  @override
  Future<LateArrivalListEnvelope> list(int? page, int? perPage) =>
      throw UnimplementedError();
}

/// Records the authenticated download instead of touching the network.
class _RecordingDownloads extends FileDownloadService {
  _RecordingDownloads() : super(Dio());

  String? url;
  String? fileName;

  @override
  Future<void> downloadAndOpen({
    required String url,
    required String fileName,
  }) async {
    this.url = url;
    this.fileName = fileName;
  }
}

void main() {
  group('LateArrivalRepositoryImpl', () {
    test('submits the reason and returns the created notice', () async {
      final api = _FakeApi();
      final repository = LateArrivalRepositoryImpl(api, _RecordingDownloads());

      final result = await repository.submit(
        const LateArrivalSubmission(reason: 'Ban motor bocor di jalan.'),
      );

      expect(result, isA<Success<LateArrivalNoticeModel>>());
      expect(api.sentReason, 'Ban motor bocor di jalan.');
      expect(api.sentAttachment, isNull);
    });

    test('maps a send timeout to RequestTimeoutException', () async {
      final repository = LateArrivalRepositoryImpl(
        _FakeApi(
          createError: DioException(
            requestOptions: RequestOptions(path: '/late-arrival-notices'),
            type: DioExceptionType.sendTimeout,
          ),
        ),
        _RecordingDownloads(),
      );

      final result = await repository.submit(
        const LateArrivalSubmission(reason: 'Ban motor bocor di jalan.'),
      );

      expect((result as Failure).exception, isA<RequestTimeoutException>());
    });

    test('maps a 409 to a ServerException with the server message', () async {
      final options = RequestOptions(path: '/late-arrival-notices');
      final repository = LateArrivalRepositoryImpl(
        _FakeApi(
          createError: DioException(
            requestOptions: options,
            type: DioExceptionType.badResponse,
            response: Response(
              requestOptions: options,
              statusCode: 409,
              data: {
                'message':
                    'Anda sudah mengajukan Izin Datang Terlambat hari ini.',
              },
            ),
          ),
        ),
        _RecordingDownloads(),
      );

      final result = await repository.submit(
        const LateArrivalSubmission(reason: 'Ban motor bocor di jalan.'),
      );

      final exception = (result as Failure).exception;
      expect(exception, isA<ServerException>());
      expect((exception as ServerException).statusCode, 409);
      expect(
        exception.message,
        'Anda sudah mengajukan Izin Datang Terlambat hari ini.',
      );
    });

    test('opens the attachment through the authorized endpoint', () async {
      final downloads = _RecordingDownloads();
      final repository = LateArrivalRepositoryImpl(_FakeApi(), downloads);

      final result = await repository.openAttachment(_notice);

      expect(result, isA<Success<void>>());
      expect(downloads.url, '/late-arrival-notices/9/attachment');
      expect(downloads.fileName, 'lampiran-idt-9.pdf');
    });

    test('a notice without an attachment has nothing to open', () async {
      final downloads = _RecordingDownloads();
      final repository = LateArrivalRepositoryImpl(_FakeApi(), downloads);

      final result = await repository.openAttachment(
        _notice.copyWith(hasAttachment: false, attachmentName: null),
      );

      expect((result as Failure).exception, isA<FileOpenException>());
      expect(downloads.url, isNull);
    });
  });
}
