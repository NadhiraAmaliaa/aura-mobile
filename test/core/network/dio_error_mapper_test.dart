import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/network/dio_error_mapper.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

// The connection failures a participant can meet are worded in Indonesian,
// and never claim "no internet" when only the AURA server may be unreachable.

final _request = RequestOptions(path: '/attendance/check-in');

void main() {
  test('a connection that cannot be made: the server cannot be reached, '
      'without assuming the internet is down', () {
    final mapped = mapDioException(
      DioException.connectionError(
        requestOptions: _request,
        reason: 'Connection refused',
      ),
    );

    expect(mapped, isA<NetworkException>());
    expect(
      mapped.message,
      'Tidak dapat terhubung ke server AURA. Periksa koneksi internet Anda, '
      'lalu coba lagi.',
    );
  });

  test('every timeout: the server did not answer', () {
    for (final exception in [
      DioException.connectionTimeout(
        timeout: const Duration(seconds: 8),
        requestOptions: _request,
      ),
      DioException.sendTimeout(
        timeout: const Duration(seconds: 15),
        requestOptions: _request,
      ),
      DioException.receiveTimeout(
        timeout: const Duration(seconds: 15),
        requestOptions: _request,
      ),
    ]) {
      final mapped = mapDioException(exception);
      expect(
        mapped,
        isA<RequestTimeoutException>(),
        reason: '${exception.type}',
      );
      expect(
        mapped.message,
        'Server AURA tidak merespons. Periksa koneksi internet Anda, lalu '
        'coba lagi.',
        reason: '${exception.type}',
      );
    }
  });

  test('a certificate that cannot be verified', () {
    final mapped = mapDioException(
      DioException.badCertificate(requestOptions: _request),
    );

    expect(mapped, isA<NetworkException>());
    expect(
      mapped.message,
      'Koneksi aman ke server AURA tidak dapat diverifikasi. Periksa jaringan '
      'Anda, lalu coba lagi.',
    );
  });

  test("the server's own message for a refused request is kept as given", () {
    final mapped = mapDioException(
      DioException.badResponse(
        statusCode: 422,
        requestOptions: _request,
        response: Response(
          requestOptions: _request,
          statusCode: 422,
          data: {'message': 'Anda sudah melakukan check in hari ini.'},
        ),
      ),
    );

    expect(mapped, isA<ValidationException>());
    expect(mapped.message, 'Anda sudah melakukan check in hari ini.');
  });

  test('no default network or timeout message is left in English', () {
    expect(const NetworkException().message, networkErrorMessage);
    expect(const RequestTimeoutException().message, timeoutErrorMessage);
    for (final message in [
      networkErrorMessage,
      timeoutErrorMessage,
      certificateErrorMessage,
    ]) {
      expect(message, isNot(contains('internet connection')));
      expect(message, isNot(contains('timed out')));
      expect(message.toLowerCase(), contains('server aura'));
    }
  });
}
