import 'dart:async';
import 'dart:io';

import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/core/providers/core_providers.dart';
import 'package:aura_mobile/features/auth/data/auth_providers.dart';
import 'package:aura_mobile/features/auth/data/models/auth_models.dart';
import 'package:aura_mobile/features/auth/data/models/user_model.dart';
import 'package:aura_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_notifier.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A scriptable auth repository: a stored token, a scripted `/auth/me` result,
/// and an optional cached profile. Records whether the session was cleared.
class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.token, required this.meResult, this.cached});

  String? token;
  ApiResult<UserModel> meResult;
  UserModel? cached;
  bool loggedOut = false;

  /// When set, `/auth/me` and the logout call wait here, so the moments while
  /// they are in flight are observable.
  Completer<void>? meGate;
  Completer<void>? logoutGate;

  @override
  Future<String?> currentToken() async => token;

  @override
  Future<ApiResult<UserModel>> me() async {
    await meGate?.future;
    return meResult;
  }

  @override
  Future<UserModel?> cachedUser() async => cached;

  @override
  Future<ApiResult<void>> logout() async {
    await logoutGate?.future;
    loggedOut = true;
    token = null;
    cached = null;
    return const Success<void>(null);
  }

  @override
  Future<ApiResult<UserModel>> login(LoginRequest request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<UserModel>> updateContact(ContactUpdateRequest request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<void>> updatePassword(PasswordUpdateRequest request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<UserModel>> updateAvatar(File photo) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<UserModel>> deleteAvatar() => throw UnimplementedError();
}

const _user = UserModel(id: 7, name: 'Intern Satu', role: 'intern');

ProviderContainer _containerFor(_FakeAuthRepository repository) {
  return ProviderContainer.test(
    overrides: [authRepositoryProvider.overrideWithValue(repository)],
  );
}

void main() {
  group('AuthNotifier.build (cold-start session restore)', () {
    test(
      'restores the cached session when the backend is unreachable',
      () async {
        final repository = _FakeAuthRepository(
          token: 'valid-token',
          meResult: Failure(const NetworkException()),
          cached: _user,
        );
        final container = _containerFor(repository);

        final state = await container.read(authProvider.future);

        expect(state, isA<Authenticated>());
        expect((state as Authenticated).user, _user);
        // A transient failure must never clear a previously valid session.
        expect(repository.loggedOut, isFalse);
        expect(repository.token, 'valid-token');
      },
    );

    test('logs the user out when the server explicitly returns 401', () async {
      final repository = _FakeAuthRepository(
        token: 'expired-token',
        meResult: Failure(const UnauthorizedException()),
        cached: _user,
      );
      final container = _containerFor(repository);

      final state = await container.read(authProvider.future);

      expect(state, isA<Unauthenticated>());
      // Session cleared even though a cached profile existed.
      expect(repository.loggedOut, isTrue);
    });

    test('authenticates from a successful /auth/me', () async {
      final repository = _FakeAuthRepository(
        token: 'valid-token',
        meResult: const Success(_user),
      );
      final container = _containerFor(repository);

      final state = await container.read(authProvider.future);

      expect(state, isA<Authenticated>());
      expect((state as Authenticated).user, _user);
      expect(repository.loggedOut, isFalse);
    });

    test('stays unauthenticated when there is no stored token', () async {
      final repository = _FakeAuthRepository(
        token: null,
        meResult: Failure(const NetworkException()),
        cached: _user,
      );
      final container = _containerFor(repository);

      final state = await container.read(authProvider.future);

      expect(state, isA<Unauthenticated>());
    });

    test(
      'is unauthenticated offline when no profile has been cached yet',
      () async {
        final repository = _FakeAuthRepository(
          token: 'valid-token',
          meResult: Failure(const RequestTimeoutException()),
          cached: null,
        );
        final container = _containerFor(repository);

        final state = await container.read(authProvider.future);

        expect(state, isA<Unauthenticated>());
        // Token is preserved (not a 401), so a later online launch can validate.
        expect(repository.loggedOut, isFalse);
      },
    );
  });

  group('a session the server rejects while the app is in use', () {
    /// A signed-in session, with every auth state it goes through recorded.
    Future<({ProviderContainer container, List<AuthState> states})> signedIn(
      _FakeAuthRepository repository,
    ) async {
      final container = _containerFor(repository);
      await container.read(authProvider.future);
      final states = <AuthState>[];
      container.listen(authProvider, (_, next) {
        if (next case AsyncData(:final value)) states.add(value);
      });
      return (container: container, states: states);
    }

    void revoke(ProviderContainer container) =>
        container.read(sessionRevocationProvider.notifier).revoked();

    test('signs out once and leaves a notice for Login, without calling the '
        'server', () async {
      final repository = _FakeAuthRepository(
        token: 'valid-token',
        meResult: const Success(_user),
      );
      final (:container, :states) = await signedIn(repository);

      // Several requests rejected at once.
      revoke(container);
      revoke(container);
      revoke(container);

      expect(container.read(authProvider).value, isA<Unauthenticated>());
      expect(states, [const AuthState.unauthenticated()]);
      // The token is already gone: no logout request.
      expect(repository.loggedOut, isFalse);
      final notice = container.read(sessionExpiredNoticeProvider.notifier);
      expect(notice.consume(), isTrue);
      expect(notice.consume(), isFalse, reason: 'shown once');
    });

    test('is ignored when nobody is signed in', () async {
      final repository = _FakeAuthRepository(
        token: null,
        meResult: Failure(const NetworkException()),
      );
      final (:container, :states) = await signedIn(repository);

      revoke(container);

      expect(container.read(authProvider).value, isA<Unauthenticated>());
      expect(states, isEmpty);
      expect(container.read(sessionExpiredNoticeProvider), isFalse);
    });

    test('is left to the cold start while the session is still being '
        'resolved', () async {
      final repository = _FakeAuthRepository(
        token: 'expired-token',
        meResult: Failure(const UnauthorizedException()),
        cached: _user,
      )..meGate = Completer<void>();
      final container = _containerFor(repository);
      final resolved = container.read(authProvider.future);
      await Future<void>.delayed(Duration.zero);

      // The interceptor reports the rejected /auth/me mid-resolution.
      revoke(container);
      repository.meGate!.complete();

      expect(await resolved, isA<Unauthenticated>());
      expect(repository.loggedOut, isTrue);
      // A cold start signs out quietly, as before.
      expect(container.read(sessionExpiredNoticeProvider), isFalse);
    });

    test('is not reported as expired during a manual logout', () async {
      final repository = _FakeAuthRepository(
        token: 'revoked-token',
        meResult: const Success(_user),
      );
      final (:container, :states) = await signedIn(repository);
      repository.logoutGate = Completer<void>();

      final logout = container.read(authProvider.notifier).logout();
      await Future<void>.delayed(Duration.zero);
      // The logout request itself is answered 401.
      revoke(container);
      repository.logoutGate!.complete();
      await logout;

      expect(container.read(authProvider).value, isA<Unauthenticated>());
      expect(states, [const AuthState.unauthenticated()]);
      expect(repository.loggedOut, isTrue);
      expect(container.read(sessionExpiredNoticeProvider), isFalse);
    });

    test('a new sign-in drops a notice not yet shown', () async {
      final repository = _FakeAuthRepository(
        token: 'valid-token',
        meResult: const Success(_user),
      );
      final (:container, :states) = await signedIn(repository);
      revoke(container);

      container.read(authProvider.notifier).onAuthenticated(_user);

      expect(container.read(sessionExpiredNoticeProvider), isFalse);
      expect(container.read(authProvider).value, isA<Authenticated>());
    });
  });
}
