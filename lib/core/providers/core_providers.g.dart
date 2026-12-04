// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'core_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Resolved app environment. Overridden in `main()` with the concrete instance
/// so the whole tree shares one source of truth.

@ProviderFor(appEnv)
final appEnvProvider = AppEnvProvider._();

/// Resolved app environment. Overridden in `main()` with the concrete instance
/// so the whole tree shares one source of truth.

final class AppEnvProvider extends $FunctionalProvider<AppEnv, AppEnv, AppEnv>
    with $Provider<AppEnv> {
  /// Resolved app environment. Overridden in `main()` with the concrete instance
  /// so the whole tree shares one source of truth.
  AppEnvProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appEnvProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appEnvHash();

  @$internal
  @override
  $ProviderElement<AppEnv> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppEnv create(Ref ref) {
    return appEnv(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppEnv value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppEnv>(value),
    );
  }
}

String _$appEnvHash() => r'f9aa23533122bc4c2959f58672382c8307f8e0d0';

/// Secure storage wrapper (tokens etc.).

@ProviderFor(secureStorage)
final secureStorageProvider = SecureStorageProvider._();

/// Secure storage wrapper (tokens etc.).

final class SecureStorageProvider
    extends
        $FunctionalProvider<
          SecureStorageService,
          SecureStorageService,
          SecureStorageService
        >
    with $Provider<SecureStorageService> {
  /// Secure storage wrapper (tokens etc.).
  SecureStorageProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'secureStorageProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$secureStorageHash();

  @$internal
  @override
  $ProviderElement<SecureStorageService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SecureStorageService create(Ref ref) {
    return secureStorage(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SecureStorageService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SecureStorageService>(value),
    );
  }
}

String _$secureStorageHash() => r'89f21a25a27c36c6b6f54930999ef4f46b858309';

/// Signals that the server rejected the session in use: the auth interceptor
/// got a `401` for the stored token and deleted it. Each rejection bumps the
/// count; `AuthNotifier` listens and signs the user out.

@ProviderFor(SessionRevocation)
final sessionRevocationProvider = SessionRevocationProvider._();

/// Signals that the server rejected the session in use: the auth interceptor
/// got a `401` for the stored token and deleted it. Each rejection bumps the
/// count; `AuthNotifier` listens and signs the user out.
final class SessionRevocationProvider
    extends $NotifierProvider<SessionRevocation, int> {
  /// Signals that the server rejected the session in use: the auth interceptor
  /// got a `401` for the stored token and deleted it. Each rejection bumps the
  /// count; `AuthNotifier` listens and signs the user out.
  SessionRevocationProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sessionRevocationProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sessionRevocationHash();

  @$internal
  @override
  SessionRevocation create() => SessionRevocation();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$sessionRevocationHash() => r'8a5d94700fb59cc06332b9d1b44f1738e04f9261';

/// Signals that the server rejected the session in use: the auth interceptor
/// got a `401` for the stored token and deleted it. Each rejection bumps the
/// count; `AuthNotifier` listens and signs the user out.

abstract class _$SessionRevocation extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The single shared Dio instance, configured from [appEnvProvider].

@ProviderFor(dio)
final dioProvider = DioProvider._();

/// The single shared Dio instance, configured from [appEnvProvider].

final class DioProvider extends $FunctionalProvider<Dio, Dio, Dio>
    with $Provider<Dio> {
  /// The single shared Dio instance, configured from [appEnvProvider].
  DioProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dioProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dioHash();

  @$internal
  @override
  $ProviderElement<Dio> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Dio create(Ref ref) {
    return dio(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Dio value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Dio>(value),
    );
  }
}

String _$dioHash() => r'ca25aa5fcf975436b00a65cdb4780decd1b7baa5';
