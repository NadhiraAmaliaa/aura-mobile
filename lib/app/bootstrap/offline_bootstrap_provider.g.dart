// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'offline_bootstrap_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Prepares the minimum offline dataset a freshly-authenticated user needs to
/// open the Attendance flow without connectivity:
///
/// - the attendance dashboard (today's state + monthly recap), keyed to the
///   authenticated user;
/// - the office geofence configuration (shared across users).
///
/// The profile/user record is already persisted by [AuthRepository.login] and
/// `me()` (see `cachedUser`), so it is not re-fetched here.
///
/// Readiness is defined as "the minimum dataset is stored for the authenticated
/// user". When it is already cached — e.g. an offline cold start after a prior
/// session — the bootstrap resolves immediately without touching the network.
/// Otherwise it fetches and persists whatever is missing, which requires
/// connectivity; a fresh login while offline therefore surfaces an error that
/// the bootstrap gate (over Home, see `BootstrapGate`) presents with a retry,
/// instead of silently failing later inside the Attendance flow.
///
/// The bootstrap is strictly scoped to [currentUserIdProvider]: it never reads
/// or writes another user's cache, and it re-runs when the active user changes.
///
/// The resolved value is the id of the user the dataset was prepared for
/// (`null` while signed out), so readiness can be checked against the session
/// that is actually active — see [isOfflineBootstrapReady].

@ProviderFor(OfflineBootstrap)
final offlineBootstrapProvider = OfflineBootstrapProvider._();

/// Prepares the minimum offline dataset a freshly-authenticated user needs to
/// open the Attendance flow without connectivity:
///
/// - the attendance dashboard (today's state + monthly recap), keyed to the
///   authenticated user;
/// - the office geofence configuration (shared across users).
///
/// The profile/user record is already persisted by [AuthRepository.login] and
/// `me()` (see `cachedUser`), so it is not re-fetched here.
///
/// Readiness is defined as "the minimum dataset is stored for the authenticated
/// user". When it is already cached — e.g. an offline cold start after a prior
/// session — the bootstrap resolves immediately without touching the network.
/// Otherwise it fetches and persists whatever is missing, which requires
/// connectivity; a fresh login while offline therefore surfaces an error that
/// the bootstrap gate (over Home, see `BootstrapGate`) presents with a retry,
/// instead of silently failing later inside the Attendance flow.
///
/// The bootstrap is strictly scoped to [currentUserIdProvider]: it never reads
/// or writes another user's cache, and it re-runs when the active user changes.
///
/// The resolved value is the id of the user the dataset was prepared for
/// (`null` while signed out), so readiness can be checked against the session
/// that is actually active — see [isOfflineBootstrapReady].
final class OfflineBootstrapProvider
    extends $AsyncNotifierProvider<OfflineBootstrap, int?> {
  /// Prepares the minimum offline dataset a freshly-authenticated user needs to
  /// open the Attendance flow without connectivity:
  ///
  /// - the attendance dashboard (today's state + monthly recap), keyed to the
  ///   authenticated user;
  /// - the office geofence configuration (shared across users).
  ///
  /// The profile/user record is already persisted by [AuthRepository.login] and
  /// `me()` (see `cachedUser`), so it is not re-fetched here.
  ///
  /// Readiness is defined as "the minimum dataset is stored for the authenticated
  /// user". When it is already cached — e.g. an offline cold start after a prior
  /// session — the bootstrap resolves immediately without touching the network.
  /// Otherwise it fetches and persists whatever is missing, which requires
  /// connectivity; a fresh login while offline therefore surfaces an error that
  /// the bootstrap gate (over Home, see `BootstrapGate`) presents with a retry,
  /// instead of silently failing later inside the Attendance flow.
  ///
  /// The bootstrap is strictly scoped to [currentUserIdProvider]: it never reads
  /// or writes another user's cache, and it re-runs when the active user changes.
  ///
  /// The resolved value is the id of the user the dataset was prepared for
  /// (`null` while signed out), so readiness can be checked against the session
  /// that is actually active — see [isOfflineBootstrapReady].
  OfflineBootstrapProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'offlineBootstrapProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$offlineBootstrapHash();

  @$internal
  @override
  OfflineBootstrap create() => OfflineBootstrap();
}

String _$offlineBootstrapHash() => r'4cb29f80c6e8283111346b8d3c884d820dd6e7f5';

/// Prepares the minimum offline dataset a freshly-authenticated user needs to
/// open the Attendance flow without connectivity:
///
/// - the attendance dashboard (today's state + monthly recap), keyed to the
///   authenticated user;
/// - the office geofence configuration (shared across users).
///
/// The profile/user record is already persisted by [AuthRepository.login] and
/// `me()` (see `cachedUser`), so it is not re-fetched here.
///
/// Readiness is defined as "the minimum dataset is stored for the authenticated
/// user". When it is already cached — e.g. an offline cold start after a prior
/// session — the bootstrap resolves immediately without touching the network.
/// Otherwise it fetches and persists whatever is missing, which requires
/// connectivity; a fresh login while offline therefore surfaces an error that
/// the bootstrap gate (over Home, see `BootstrapGate`) presents with a retry,
/// instead of silently failing later inside the Attendance flow.
///
/// The bootstrap is strictly scoped to [currentUserIdProvider]: it never reads
/// or writes another user's cache, and it re-runs when the active user changes.
///
/// The resolved value is the id of the user the dataset was prepared for
/// (`null` while signed out), so readiness can be checked against the session
/// that is actually active — see [isOfflineBootstrapReady].

abstract class _$OfflineBootstrap extends $AsyncNotifier<int?> {
  FutureOr<int?> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<int?>, int?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<int?>, int?>,
              AsyncValue<int?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
