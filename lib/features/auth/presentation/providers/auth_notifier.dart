import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_result.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/auth_providers.dart';
import '../../data/models/user_model.dart';
import '../../domain/repositories/auth_repository.dart';
import 'auth_state.dart';

part 'auth_notifier.g.dart';

/// Global session ViewModel.
///
/// `build()` resolves the session on cold start (reads the stored token and
/// validates it via `/auth/me`). The surrounding [AsyncValue] models the
/// resolving phase, so the router can show a splash while `loading`. Login and
/// logout flip the resolved [AuthState].
///
/// Offline resilience: a transient validation failure (no network, timeout,
/// unreachable server, 5xx) must NOT drop a previously authenticated user. The
/// session is restored from the on-device user cache in that case; only an
/// explicit `401` (invalid/expired token) clears the session and requires a new
/// login.
///
/// The same holds while the app is in use: when the server rejects the session
/// (the auth interceptor deleted the token after a `401`, see
/// [SessionRevocation]), the user is signed out once and Login tells them why
/// ([SessionExpiredNotice]). Nothing else is cleared: the offline attendance
/// queue and the user's caches stay, and are sent after the next sign-in.
@Riverpod(keepAlive: true)
class AuthNotifier extends _$AuthNotifier {
  /// Set while [logout] runs, so its own `401` (a session already revoked)
  /// does not also read as an expired session.
  bool _signingOut = false;

  @override
  Future<AuthState> build() async {
    ref.listen(sessionRevocationProvider, (_, _) => _onSessionRevoked());
    final repository = ref.watch(authRepositoryProvider);
    final token = await repository.currentToken();
    if (token == null || token.isEmpty) {
      return const AuthState.unauthenticated();
    }

    final result = await repository.me();
    return switch (result) {
      Success(:final data) => AuthState.authenticated(data),
      // Token explicitly rejected by the server → require a fresh login.
      Failure(:final exception) when exception is UnauthorizedException =>
        await _clearSession(repository),
      // Backend unreachable (offline / timeout / 5xx) → keep the local session
      // alive using the cached profile so the app is usable offline.
      Failure() => await _restoreFromCache(repository),
    };
  }

  Future<AuthState> _restoreFromCache(AuthRepository repository) async {
    final cached = await repository.cachedUser();
    return cached != null
        ? AuthState.authenticated(cached)
        : const AuthState.unauthenticated();
  }

  Future<AuthState> _clearSession(AuthRepository repository) async {
    await repository.logout();
    return const AuthState.unauthenticated();
  }

  /// Signs out a live session the server has rejected. Ignored while the
  /// session is still being resolved (a cold-start `401` is handled by
  /// [build]), when nobody is signed in (so simultaneous `401`s sign out only
  /// once) and during [logout]. The token is already deleted, so the server is
  /// not called.
  void _onSessionRevoked() {
    if (_signingOut || state.isLoading || state.value is! Authenticated) return;
    state = const AsyncData(AuthState.unauthenticated());
    ref.read(sessionExpiredNoticeProvider.notifier).raise();
  }

  /// Promote the session to authenticated after a successful login.
  void onAuthenticated(UserModel user) {
    // A notice not yet shown belongs to the session that ended, not this one.
    ref.read(sessionExpiredNoticeProvider.notifier).consume();
    state = AsyncData(AuthState.authenticated(user));
  }

  /// Replace the authenticated user in place (e.g. after a profile edit) so
  /// screens watching the session reflect the change immediately. No-op when
  /// the session is not currently authenticated.
  void updateUser(UserModel user) {
    if (state.value is Authenticated) {
      state = AsyncData(AuthState.authenticated(user));
    }
  }

  /// Revoke the token server-side (best effort) and drop to unauthenticated.
  Future<void> logout() async {
    _signingOut = true;
    try {
      await ref.read(authRepositoryProvider).logout();
    } finally {
      _signingOut = false;
    }
    state = const AsyncData(AuthState.unauthenticated());
  }
}

/// "Sesi Anda telah berakhir" for Login to show once, after [AuthNotifier]
/// signed out a session the server rejected.
@Riverpod(keepAlive: true)
class SessionExpiredNotice extends _$SessionExpiredNotice {
  @override
  bool build() => false;

  void raise() => state = true;

  /// Whether a notice is waiting to be shown; it is cleared either way, so it
  /// shows once.
  bool consume() {
    final pending = state;
    state = false;
    return pending;
  }
}
