// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'home_dashboard_snapshot_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The signed-in user's attendance dashboard as last stored on this device,
/// for Home's summary card to show at once while the live dashboard loads.
///
/// Read-only and display-only: it never fetches, never writes the cache, and
/// is only watched until `attendanceDashboardProvider` (which still loads from
/// the server first, and which every attendance rule keeps using) has
/// something to show. The snapshot is the one the offline bootstrap guarantees
/// before Home opens, kept current by every successful dashboard load and
/// every synced check-in/check-out.
///
/// Scoped to [currentUserIdProvider], like the cache itself: it re-reads when
/// the user changes, and never returns another user's snapshot. `null` when
/// signed out, when nothing is stored for this user, or when the store cannot
/// be read; Home then shows its spinner exactly as before.

@ProviderFor(homeDashboardSnapshot)
final homeDashboardSnapshotProvider = HomeDashboardSnapshotProvider._();

/// The signed-in user's attendance dashboard as last stored on this device,
/// for Home's summary card to show at once while the live dashboard loads.
///
/// Read-only and display-only: it never fetches, never writes the cache, and
/// is only watched until `attendanceDashboardProvider` (which still loads from
/// the server first, and which every attendance rule keeps using) has
/// something to show. The snapshot is the one the offline bootstrap guarantees
/// before Home opens, kept current by every successful dashboard load and
/// every synced check-in/check-out.
///
/// Scoped to [currentUserIdProvider], like the cache itself: it re-reads when
/// the user changes, and never returns another user's snapshot. `null` when
/// signed out, when nothing is stored for this user, or when the store cannot
/// be read; Home then shows its spinner exactly as before.

final class HomeDashboardSnapshotProvider
    extends
        $FunctionalProvider<
          AsyncValue<AttendanceDashboardModel?>,
          AttendanceDashboardModel?,
          FutureOr<AttendanceDashboardModel?>
        >
    with
        $FutureModifier<AttendanceDashboardModel?>,
        $FutureProvider<AttendanceDashboardModel?> {
  /// The signed-in user's attendance dashboard as last stored on this device,
  /// for Home's summary card to show at once while the live dashboard loads.
  ///
  /// Read-only and display-only: it never fetches, never writes the cache, and
  /// is only watched until `attendanceDashboardProvider` (which still loads from
  /// the server first, and which every attendance rule keeps using) has
  /// something to show. The snapshot is the one the offline bootstrap guarantees
  /// before Home opens, kept current by every successful dashboard load and
  /// every synced check-in/check-out.
  ///
  /// Scoped to [currentUserIdProvider], like the cache itself: it re-reads when
  /// the user changes, and never returns another user's snapshot. `null` when
  /// signed out, when nothing is stored for this user, or when the store cannot
  /// be read; Home then shows its spinner exactly as before.
  HomeDashboardSnapshotProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'homeDashboardSnapshotProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$homeDashboardSnapshotHash();

  @$internal
  @override
  $FutureProviderElement<AttendanceDashboardModel?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<AttendanceDashboardModel?> create(Ref ref) {
    return homeDashboardSnapshot(ref);
  }
}

String _$homeDashboardSnapshotHash() =>
    r'c4ff711fdee3f64634ba2a621f25a122eee29938';
