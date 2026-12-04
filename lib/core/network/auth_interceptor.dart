import 'package:dio/dio.dart';

import '../storage/secure_storage.dart';
import '../storage/storage_keys.dart';

/// Attaches the bearer token to outgoing requests and reacts to `401`s.
///
/// A `401` ends the session only when the server rejected the session in use:
/// the request carried the token that is still stored, and the answer is the
/// API's own JSON error (Laravel answers `{"message":"Unauthenticated."}`). The
/// token is then deleted and [onSessionRevoked] runs, which signs the user out
/// (see `AuthNotifier`). Anything else is left alone:
///
/// - a request sent without a token (login, or after the token was dropped);
/// - a stale answer to a request made with an earlier session's token, so it
///   can never delete the token of a session signed in since;
/// - a `401` that is not the API's JSON (e.g. a proxy's page).
///
/// The comparison and the deletion are one step ([SecureStorageService
/// .deleteIfEquals]), so of several simultaneous `401`s for the same token only
/// the first one ends the session. Network failures, timeouts and other
/// statuses never reach this branch.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._storage, {this.onSessionRevoked});

  final SecureStorageService _storage;

  /// Runs once when the session in use has been rejected and its token
  /// deleted.
  final void Function()? onSessionRevoked;

  static const _bearer = 'Bearer ';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _storage.read(StorageKeys.accessToken);
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = '$_bearer$token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final response = err.response;
    final sentToken = _sentToken(err.requestOptions);
    if (response?.statusCode == 401 &&
        response?.data is Map &&
        sentToken != null &&
        await _storage.deleteIfEquals(StorageKeys.accessToken, sentToken)) {
      onSessionRevoked?.call();
    }
    handler.next(err);
  }

  /// The token [options] was sent with, if any.
  static String? _sentToken(RequestOptions options) {
    final header = options.headers['Authorization'];
    if (header is! String || !header.startsWith(_bearer)) return null;
    final token = header.substring(_bearer.length);
    return token.isEmpty ? null : token;
  }
}
