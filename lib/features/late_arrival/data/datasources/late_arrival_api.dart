import 'dart:io';

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/late_arrival_models.dart';

part 'late_arrival_api.g.dart';

/// Typed Izin Datang Terlambat endpoints. Paths are relative to the versioned
/// base URL (`.../api/v1`) and start with a leading slash so Dio's
/// string-concatenation join preserves the `v1` segment (architecture doc §7).
///
/// Submission is multipart (optional attachment) and online only; there is no
/// edit, cancel or approval endpoint. The attachment is fetched through
/// [FileDownloadService], not through this typed client.
@RestApi()
abstract class LateArrivalApi {
  factory LateArrivalApi(Dio dio, {String baseUrl}) = _LateArrivalApi;

  /// A page of the intern's own notices, newest first. [page] is 1-based;
  /// [perPage] is clamped server-side (max 50).
  @GET('/late-arrival-notices')
  Future<LateArrivalListEnvelope> list(
    @Query('page') int? page,
    @Query('per_page') int? perPage,
  );

  /// Submit today's notice. The backend decides the date; [attachment] is
  /// optional. Returns the created notice wrapped in `data`.
  @POST('/late-arrival-notices')
  @MultiPart()
  Future<LateArrivalNoticeEnvelope> create({
    @Part(name: 'reason') required String reason,
    @Part(name: 'attachment') File? attachment,
  });
}
