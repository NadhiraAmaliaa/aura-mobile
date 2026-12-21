import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/files/file_download_service.dart';
import '../../../core/providers/core_providers.dart';
import 'datasources/late_arrival_api.dart';
import 'repositories/late_arrival_repository.dart';
import 'repositories/late_arrival_repository_impl.dart';

part 'late_arrival_providers.g.dart';

/// Send timeout of the Izin Datang Terlambat submission: an attachment of up
/// to 5 MB on a slow mobile connection needs longer than the app's 15 s.
const lateArrivalUploadSendTimeout = Duration(seconds: 60);

/// Receive timeout of the Izin Datang Terlambat submission, for the response
/// once the upload is through (the server stores the file and notifies the
/// Mentor).
const lateArrivalUploadReceiveTimeout = Duration(seconds: 30);

/// [dio] for the Izin Datang Terlambat submission only: the same base URL,
/// headers, interceptors and connection pool, with the longer upload send and
/// receive timeouts. The connect timeout and every other request (the IDT
/// history included) keep the shared client's timeouts.
Dio lateArrivalUploadDio(Dio dio) => dio.clone(
  options: dio.options.copyWith(
    sendTimeout: lateArrivalUploadSendTimeout,
    receiveTimeout: lateArrivalUploadReceiveTimeout,
  ),
);

/// Retrofit Izin Datang Terlambat client bound to the shared Dio instance.
@riverpod
LateArrivalApi lateArrivalApi(Ref ref) =>
    LateArrivalApi(ref.watch(dioProvider));

/// The Izin Datang Terlambat repository seam consumed by the presentation
/// layer. Submissions go through [lateArrivalUploadDio].
@riverpod
LateArrivalRepository lateArrivalRepository(Ref ref) =>
    LateArrivalRepositoryImpl(
      ref.watch(lateArrivalApiProvider),
      ref.watch(fileDownloadServiceProvider),
      uploadApi: LateArrivalApi(lateArrivalUploadDio(ref.watch(dioProvider))),
    );
