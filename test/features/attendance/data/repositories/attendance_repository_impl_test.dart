import 'dart:convert';
import 'dart:typed_data';

import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/features/attendance/data/datasources/attendance_api.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/data/repositories/attendance_repository_impl.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// `GET /attendance/history` as the repository sends and reads it: a monthly
/// list asks for the month's working days without a record, and a page with
/// such days parses beside one from a backend that lists records only.
void main() {
  late _HistoryAdapter adapter;
  late AttendanceRepositoryImpl repository;

  setUp(() {
    adapter = _HistoryAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://aura.test/api/v1'))
      ..httpClientAdapter = adapter;
    repository = AttendanceRepositoryImpl(AttendanceApi(dio));
  });

  AttendanceHistoryModel pageOf(ApiResult<AttendanceHistoryModel> result) =>
      switch (result) {
        Success(:final data) => data,
        Failure(:final exception) => fail('unexpected failure: $exception'),
      };

  test('a monthly page asks for the days without a record', () async {
    adapter.items = [_present];

    await repository.history(page: 2, month: '2026-09');

    final uri = adapter.requests.single.uri;
    expect(uri.path, endsWith('/attendance/history'));
    expect(uri.queryParameters, {
      'page': '2',
      'month': '2026-09',
      'include_missing': '1',
    });
  });

  test('a list without a month does not ask for them', () async {
    adapter.items = [_present];

    await repository.history(page: 1);

    expect(adapter.requests.single.uri.queryParameters, {'page': '1'});
  });

  test('reads a day without a record between records, in order', () async {
    adapter.items = [_present, _notRecorded, _sick];

    final page = pageOf(await repository.history(page: 1, month: '2026-09'));

    expect(page.items.map((item) => item.attendanceDate), [
      '2026-09-18',
      '2026-09-17',
      '2026-09-16',
    ]);
    expect(page.items.map((item) => item.id), [42, null, 40]);
    expect(page.items[1].status, 'not_recorded');
    expect(page.items[1].checkInTime, isNull);
    expect(page.items[1].checkOutTime, isNull);
    // The records are read exactly as before.
    expect(page.items.first.checkInTime, '07:52');
    expect(page.items.last.statusLabel, 'Sakit');
    expect(page.pagination.total, 3);
  });

  test('reads a page from a backend that lists records only', () async {
    // An older backend ignores include_missing: every item has an id.
    adapter.items = [_present, _sick];

    final page = pageOf(await repository.history(page: 1, month: '2026-09'));

    expect(page.items.map((item) => item.id), [42, 40]);
    expect(page.pagination.total, 2);
  });
}

const _present = <String, dynamic>{
  'id': 42,
  'attendance_date': '2026-09-18',
  'check_in_time': '07:52',
  'check_out_time': '15:01',
  'check_in_latitude': '3.5952000',
  'check_in_longitude': '98.6722000',
  'check_out_latitude': null,
  'check_out_longitude': null,
  'status': 'present',
  'status_label': 'Hadir',
  'work_mode': 'wfo',
  'work_mode_label': 'Work From Office',
};

/// As the backend's MissingAttendanceDayResource sends it.
const _notRecorded = <String, dynamic>{
  'id': null,
  'attendance_date': '2026-09-17',
  'check_in_time': null,
  'check_out_time': null,
  'check_in_latitude': null,
  'check_in_longitude': null,
  'check_out_latitude': null,
  'check_out_longitude': null,
  'status': 'not_recorded',
  'status_label': 'Tidak Absen',
  'work_mode': null,
  'work_mode_label': null,
};

const _sick = <String, dynamic>{
  'id': 40,
  'attendance_date': '2026-09-16',
  'check_in_time': null,
  'check_out_time': null,
  'check_in_latitude': null,
  'check_in_longitude': null,
  'check_out_latitude': null,
  'check_out_longitude': null,
  'status': 'sick',
  'status_label': 'Sakit',
  'work_mode': null,
  'work_mode_label': null,
};

/// Answers every request with one history page holding [items].
class _HistoryAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  List<Map<String, dynamic>> items = const [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(<String, dynamic>{
        'data': <String, dynamic>{
          'items': items,
          'pagination': <String, dynamic>{
            'current_page': 1,
            'per_page': 15,
            'total': items.length,
            'last_page': 1,
            'has_more': false,
          },
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
