import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:aura_mobile/core/config/env.dart';
import 'package:aura_mobile/core/network/dio_client.dart';
import 'package:aura_mobile/core/storage/secure_storage.dart';
import 'package:aura_mobile/core/storage/storage_keys.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// In-memory [FlutterSecureStorage]. Reads can be held at [readGate] so a
/// change requested meanwhile is observable.
class _MemoryStorage implements FlutterSecureStorage {
  final values = <String, String>{};
  Completer<void>? readGate;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final key = invocation.namedArguments[#key] as String?;
    switch (invocation.memberName) {
      case #read:
        return () async {
          await readGate?.future;
          return values[key];
        }();
      case #write:
        values[key!] = invocation.namedArguments[#value] as String;
        return Future<void>.value();
      case #delete:
        values.remove(key);
        return Future<void>.value();
      case #deleteAll:
        values.clear();
        return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

/// Answers every request through [respond], recording the tokens sent.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);

  final Future<ResponseBody> Function(RequestOptions options) respond;
  final sentAuthorization = <Object?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    sentAuthorization.add(options.headers['Authorization']);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Object body) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

/// Laravel's answer for a missing, invalid or revoked token.
ResponseBody _unauthenticated() => _json(401, {'message': 'Unauthenticated.'});

class _Harness {
  _Harness(Future<ResponseBody> Function(RequestOptions options) respond)
    : memory = _MemoryStorage() {
    storage = SecureStorageService(memory);
    dio = buildDio(
      env: const AppEnv(
        flavor: Flavor.dev,
        baseUrl: 'https://aura.test/api/v1',
        sentryDsn: '',
      ),
      storage: storage,
      onSessionRevoked: () => revocations++,
    );
    adapter = _Adapter(respond);
    dio.httpClientAdapter = adapter;
  }

  final _MemoryStorage memory;
  late final SecureStorageService storage;
  late final Dio dio;
  late final _Adapter adapter;
  int revocations = 0;

  String? get token => memory.values[StorageKeys.accessToken];

  /// The request's failure, or `null` when it succeeded.
  Future<DioException?> get(String path) async {
    try {
      await dio.get<Object?>(path);
      return null;
    } on DioException catch (e) {
      return e;
    }
  }
}

void main() {
  group('a 401 for the session in use', () {
    test('deletes its token and reports the revoked session', () async {
      final app = _Harness((_) async => _unauthenticated());
      await app.storage.write(StorageKeys.accessToken, 'token-1');

      final error = await app.get('/attendance/dashboard');

      expect(error?.response?.statusCode, 401);
      expect(app.adapter.sentAuthorization, ['Bearer token-1']);
      expect(app.token, isNull);
      expect(app.revocations, 1);
    });

    test('several at once report it once', () async {
      final release = Completer<void>();
      final app = _Harness((_) async {
        await release.future;
        return _unauthenticated();
      });
      await app.storage.write(StorageKeys.accessToken, 'token-1');

      final requests = [
        app.get('/auth/me'),
        app.get('/attendance/dashboard'),
        app.get('/attendance/locations'),
      ];
      // All three are out before any answer arrives.
      while (app.adapter.sentAuthorization.length < 3) {
        await Future<void>.delayed(Duration.zero);
      }
      release.complete();
      await Future.wait(requests);

      expect(app.adapter.sentAuthorization, everyElement('Bearer token-1'));
      expect(app.token, isNull);
      expect(app.revocations, 1);
    });
  });

  group('a stale 401 never touches a newer session', () {
    test('an earlier token\'s 401 after a new sign-in keeps the new '
        'token', () async {
      final sent = Completer<void>();
      final respond = Completer<void>();
      final app = _Harness((_) async {
        sent.complete();
        await respond.future;
        return _unauthenticated();
      });
      await app.storage.write(StorageKeys.accessToken, 'old-token');

      final stale = app.get('/attendance/dashboard');
      await sent.future;
      // Signed in again while the old request was still out.
      await app.storage.write(StorageKeys.accessToken, 'new-token');
      respond.complete();
      await stale;

      expect(app.adapter.sentAuthorization, ['Bearer old-token']);
      expect(app.token, 'new-token');
      expect(app.revocations, 0);
    });

    test('a request sent without a token is not a session ending', () async {
      final app = _Harness((_) async => _unauthenticated());

      final error = await app.get('/auth/logout');

      expect(error?.response?.statusCode, 401);
      expect(app.adapter.sentAuthorization, [null]);
      expect(app.revocations, 0);
    });
  });

  group('only the API\'s own 401 ends the session', () {
    test('a 401 that is not the API\'s JSON is left alone', () async {
      final app = _Harness(
        (_) async => ResponseBody.fromString(
          '<html>401 Authorization Required</html>',
          401,
          headers: {
            Headers.contentTypeHeader: ['text/html'],
          },
        ),
      );
      await app.storage.write(StorageKeys.accessToken, 'token-1');

      await app.get('/attendance/dashboard');

      expect(app.token, 'token-1');
      expect(app.revocations, 0);
    });

    for (final (name, respond)
        in <(String, Future<ResponseBody> Function(RequestOptions))>[
          ('a 500', (_) async => _json(500, {'message': 'Server Error'})),
          (
            'a 503',
            (_) async => _json(503, {'message': 'Service Unavailable'}),
          ),
          (
            'a 403',
            (_) async => _json(403, {'message': 'Masa magang berakhir.'}),
          ),
          (
            'a 422',
            (_) async => _json(422, {
              'message': 'Data tidak valid.',
              'errors': <String, Object>{},
            }),
          ),
          (
            'a timeout',
            (options) => Future.error(
              DioException.connectionTimeout(
                timeout: const Duration(seconds: 8),
                requestOptions: options,
              ),
            ),
          ),
          (
            'no connection',
            (options) => Future.error(
              DioException.connectionError(
                requestOptions: options,
                reason: 'Failed host lookup',
              ),
            ),
          ),
        ]) {
      test('$name keeps the session', () async {
        final app = _Harness(respond);
        await app.storage.write(StorageKeys.accessToken, 'token-1');

        final error = await app.get('/attendance/dashboard');

        expect(error, isNotNull);
        expect(app.token, 'token-1');
        expect(app.revocations, 0);
      });
    }

    test('a success keeps the session', () async {
      final app = _Harness(
        (_) async => _json(200, {'data': <String, Object>{}}),
      );
      await app.storage.write(StorageKeys.accessToken, 'token-1');

      expect(await app.get('/auth/me'), isNull);
      expect(app.token, 'token-1');
      expect(app.revocations, 0);
    });
  });

  group('SecureStorageService.deleteIfEquals', () {
    test('deletes only the expected value', () async {
      final memory = _MemoryStorage();
      final storage = SecureStorageService(memory);
      await storage.write('k', 'a');

      expect(await storage.deleteIfEquals('k', 'b'), isFalse);
      expect(memory.values['k'], 'a');
      expect(await storage.deleteIfEquals('k', 'a'), isTrue);
      expect(memory.values.containsKey('k'), isFalse);
      expect(await storage.deleteIfEquals('k', 'a'), isFalse);
    });

    test('a write requested during the comparison lands after it', () async {
      final memory = _MemoryStorage();
      final storage = SecureStorageService(memory);
      await storage.write('k', 'old');

      memory.readGate = Completer<void>();
      final deleted = storage.deleteIfEquals('k', 'old');
      // A new sign-in stores its token while the old one is being compared.
      final written = storage.write('k', 'new');
      await Future<void>.delayed(Duration.zero);
      memory.readGate!.complete();
      memory.readGate = null;

      expect(await deleted, isTrue);
      await written;
      expect(memory.values['k'], 'new');
    });

    test('a failed change does not block the next one', () async {
      final storage = SecureStorageService(_ThrowingOnce());

      await expectLater(storage.write('k', 'a'), throwsA(isA<StateError>()));
      await storage.write('k', 'b');
      expect(await storage.read('k'), 'b');
    });
  });
}

/// Fails the first write, then behaves.
class _ThrowingOnce extends _MemoryStorage {
  bool _failed = false;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #write && !_failed) {
      _failed = true;
      return Future<void>.error(StateError('keystore unavailable'));
    }
    return super.noSuchMethod(invocation);
  }
}
