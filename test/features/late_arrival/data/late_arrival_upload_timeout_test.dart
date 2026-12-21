import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/core/providers/core_providers.dart';
import 'package:aura_mobile/features/late_arrival/data/late_arrival_providers.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_submission.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers every request locally and records the options it was sent with.
class _RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    await requestStream?.drain<void>();
    final body = options.method == 'POST'
        ? {
            'message': 'Izin Datang Terlambat berhasil dikirim.',
            'data': {
              'id': 1,
              'date': '2026-12-14',
              'reason': 'Ban motor bocor.',
              'has_attachment': false,
              'submitted_at': '2026-12-14T07:41:26+07:00',
            },
          }
        : {
            'data': {
              'items': <Object>[],
              'pagination': {
                'current_page': 1,
                'per_page': 15,
                'total': 0,
                'last_page': 1,
                'has_more': false,
              },
            },
          };
    return ResponseBody.fromString(
      jsonEncode(body),
      options.method == 'POST' ? 201 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// The app's shared client settings (`buildDio`) with a header interceptor
/// standing in for the auth interceptor.
Dio _sharedDio(_RecordingAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://aura.test/api/v1',
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 15),
      contentType: Headers.jsonContentType,
      headers: const {'Accept': 'application/json'},
    ),
  )..httpClientAdapter = adapter;
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        options.headers['Authorization'] = 'Bearer test-token';
        handler.next(options);
      },
    ),
  );
  return dio;
}

void main() {
  late _RecordingAdapter adapter;
  late Dio dio;
  late ProviderContainer container;

  setUp(() {
    adapter = _RecordingAdapter();
    dio = _sharedDio(adapter);
    container = ProviderContainer.test(
      overrides: [dioProvider.overrideWithValue(dio)],
    );
  });

  test('only the IDT submission gets the 60 s send / 30 s receive '
      'timeouts', () async {
    final repository = container.read(lateArrivalRepositoryProvider);

    final submitted = await repository.submit(
      const LateArrivalSubmission(reason: 'Ban motor bocor.'),
    );
    expect(submitted, isA<Success<Object?>>());
    final listed = await repository.list(page: 1, perPage: 15);
    expect(listed, isA<Success<Object?>>());

    final [post, get] = adapter.requests;
    expect(post.method, 'POST');
    expect(post.path, endsWith('/late-arrival-notices'));
    expect(post.sendTimeout, const Duration(seconds: 60));
    expect(post.receiveTimeout, const Duration(seconds: 30));
    // Connecting still fails fast, and the shared interceptors and headers
    // still apply.
    expect(post.connectTimeout, const Duration(seconds: 8));
    expect(post.headers['Authorization'], 'Bearer test-token');
    expect(post.headers['Accept'], 'application/json');
    expect(
      post.uri.toString(),
      'https://aura.test/api/v1/late-arrival-notices',
    );

    // The IDT history keeps the app's timeouts.
    expect(get.method, 'GET');
    expect(get.sendTimeout, const Duration(seconds: 15));
    expect(get.receiveTimeout, const Duration(seconds: 15));
    expect(get.connectTimeout, const Duration(seconds: 8));
  });

  test('an upload with an attachment uses the same timeouts', () async {
    final dir = await Directory.systemTemp.createTemp('idt-upload');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/bukti.pdf')..writeAsBytesSync([1, 2, 3]);

    await container
        .read(lateArrivalRepositoryProvider)
        .submit(LateArrivalSubmission(reason: 'Ban bocor.', attachment: file));

    final post = adapter.requests.single;
    expect(post.data, isA<FormData>());
    expect((post.data as FormData).files.single.key, 'attachment');
    expect(post.sendTimeout, lateArrivalUploadSendTimeout);
    expect(post.receiveTimeout, lateArrivalUploadReceiveTimeout);
  });

  test('the shared client and every other API keep their timeouts', () async {
    lateArrivalUploadDio(dio);
    container.read(lateArrivalRepositoryProvider);

    expect(dio.options.sendTimeout, const Duration(seconds: 15));
    expect(dio.options.receiveTimeout, const Duration(seconds: 15));
    expect(dio.options.connectTimeout, const Duration(seconds: 8));

    await dio.get<Object?>('/attendance/dashboard');
    final other = adapter.requests.single;
    expect(other.sendTimeout, const Duration(seconds: 15));
    expect(other.receiveTimeout, const Duration(seconds: 15));
  });
}
