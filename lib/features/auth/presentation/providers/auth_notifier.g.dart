// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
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

@ProviderFor(AuthNotifier)
final authProvider = AuthNotifierProvider._();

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
final class AuthNotifierProvider
    extends $AsyncNotifierProvider<AuthNotifier, AuthState> {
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
  AuthNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authNotifierHash();

  @$internal
  @override
  AuthNotifier create() => AuthNotifier();
}

String _$authNotifierHash() => r'7a83859367441b732dd41aaae07d485c368b33f4';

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

abstract class _$AuthNotifier extends $AsyncNotifier<AuthState> {
  FutureOr<AuthState> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<AuthState>, AuthState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<AuthState>, AuthState>,
              AsyncValue<AuthState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// "Sesi Anda telah berakhir" for Login to show once, after [AuthNotifier]
/// signed out a session the server rejected.

@ProviderFor(SessionExpiredNotice)
final sessionExpiredNoticeProvider = SessionExpiredNoticeProvider._();

/// "Sesi Anda telah berakhir" for Login to show once, after [AuthNotifier]
/// signed out a session the server rejected.
final class SessionExpiredNoticeProvider
    extends $NotifierProvider<SessionExpiredNotice, bool> {
  /// "Sesi Anda telah berakhir" for Login to show once, after [AuthNotifier]
  /// signed out a session the server rejected.
  SessionExpiredNoticeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sessionExpiredNoticeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sessionExpiredNoticeHash();

  @$internal
  @override
  SessionExpiredNotice create() => SessionExpiredNotice();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$sessionExpiredNoticeHash() =>
    r'89a065e93f00ff3677e8bb553cbaa91b1b91ad4e';

/// "Sesi Anda telah berakhir" for Login to show once, after [AuthNotifier]
/// signed out a session the server rejected.

abstract class _$SessionExpiredNotice extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
