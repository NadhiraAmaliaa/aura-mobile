// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'attendance_history_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Loads and paginates the intern's attendance history for one `yyyy-MM`
/// [month].
///
/// One provider instance per month: a month switch watches a different
/// instance, so a late response for the previous month can never land in the
/// newly selected one. The first page is fetched in `build()` and surfaced as
/// `AsyncValue<AttendanceHistoryState>` so the screen renders loading / error /
/// data exhaustively. Subsequent pages are appended via [loadMore], which keeps
/// the current data visible and toggles [AttendanceHistoryState.isLoadingMore].
///
/// The backend lists the month's records on working days plus its elapsed
/// working days without a record (`not_recorded`, null id), already merged
/// newest first and paginated together. Nothing is synthesised here: which
/// days count is decided by the backend's working-day rules alone.

@ProviderFor(AttendanceHistoryNotifier)
final attendanceHistoryProvider = AttendanceHistoryNotifierFamily._();

/// Loads and paginates the intern's attendance history for one `yyyy-MM`
/// [month].
///
/// One provider instance per month: a month switch watches a different
/// instance, so a late response for the previous month can never land in the
/// newly selected one. The first page is fetched in `build()` and surfaced as
/// `AsyncValue<AttendanceHistoryState>` so the screen renders loading / error /
/// data exhaustively. Subsequent pages are appended via [loadMore], which keeps
/// the current data visible and toggles [AttendanceHistoryState.isLoadingMore].
///
/// The backend lists the month's records on working days plus its elapsed
/// working days without a record (`not_recorded`, null id), already merged
/// newest first and paginated together. Nothing is synthesised here: which
/// days count is decided by the backend's working-day rules alone.
final class AttendanceHistoryNotifierProvider
    extends
        $AsyncNotifierProvider<
          AttendanceHistoryNotifier,
          AttendanceHistoryState
        > {
  /// Loads and paginates the intern's attendance history for one `yyyy-MM`
  /// [month].
  ///
  /// One provider instance per month: a month switch watches a different
  /// instance, so a late response for the previous month can never land in the
  /// newly selected one. The first page is fetched in `build()` and surfaced as
  /// `AsyncValue<AttendanceHistoryState>` so the screen renders loading / error /
  /// data exhaustively. Subsequent pages are appended via [loadMore], which keeps
  /// the current data visible and toggles [AttendanceHistoryState.isLoadingMore].
  ///
  /// The backend lists the month's records on working days plus its elapsed
  /// working days without a record (`not_recorded`, null id), already merged
  /// newest first and paginated together. Nothing is synthesised here: which
  /// days count is decided by the backend's working-day rules alone.
  AttendanceHistoryNotifierProvider._({
    required AttendanceHistoryNotifierFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'attendanceHistoryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$attendanceHistoryNotifierHash();

  @override
  String toString() {
    return r'attendanceHistoryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  AttendanceHistoryNotifier create() => AttendanceHistoryNotifier();

  @override
  bool operator ==(Object other) {
    return other is AttendanceHistoryNotifierProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$attendanceHistoryNotifierHash() =>
    r'f728c128c885d4d5da880f387dca44311cd22cda';

/// Loads and paginates the intern's attendance history for one `yyyy-MM`
/// [month].
///
/// One provider instance per month: a month switch watches a different
/// instance, so a late response for the previous month can never land in the
/// newly selected one. The first page is fetched in `build()` and surfaced as
/// `AsyncValue<AttendanceHistoryState>` so the screen renders loading / error /
/// data exhaustively. Subsequent pages are appended via [loadMore], which keeps
/// the current data visible and toggles [AttendanceHistoryState.isLoadingMore].
///
/// The backend lists the month's records on working days plus its elapsed
/// working days without a record (`not_recorded`, null id), already merged
/// newest first and paginated together. Nothing is synthesised here: which
/// days count is decided by the backend's working-day rules alone.

final class AttendanceHistoryNotifierFamily extends $Family
    with
        $ClassFamilyOverride<
          AttendanceHistoryNotifier,
          AsyncValue<AttendanceHistoryState>,
          AttendanceHistoryState,
          FutureOr<AttendanceHistoryState>,
          String
        > {
  AttendanceHistoryNotifierFamily._()
    : super(
        retry: null,
        name: r'attendanceHistoryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Loads and paginates the intern's attendance history for one `yyyy-MM`
  /// [month].
  ///
  /// One provider instance per month: a month switch watches a different
  /// instance, so a late response for the previous month can never land in the
  /// newly selected one. The first page is fetched in `build()` and surfaced as
  /// `AsyncValue<AttendanceHistoryState>` so the screen renders loading / error /
  /// data exhaustively. Subsequent pages are appended via [loadMore], which keeps
  /// the current data visible and toggles [AttendanceHistoryState.isLoadingMore].
  ///
  /// The backend lists the month's records on working days plus its elapsed
  /// working days without a record (`not_recorded`, null id), already merged
  /// newest first and paginated together. Nothing is synthesised here: which
  /// days count is decided by the backend's working-day rules alone.

  AttendanceHistoryNotifierProvider call(String month) =>
      AttendanceHistoryNotifierProvider._(argument: month, from: this);

  @override
  String toString() => r'attendanceHistoryProvider';
}

/// Loads and paginates the intern's attendance history for one `yyyy-MM`
/// [month].
///
/// One provider instance per month: a month switch watches a different
/// instance, so a late response for the previous month can never land in the
/// newly selected one. The first page is fetched in `build()` and surfaced as
/// `AsyncValue<AttendanceHistoryState>` so the screen renders loading / error /
/// data exhaustively. Subsequent pages are appended via [loadMore], which keeps
/// the current data visible and toggles [AttendanceHistoryState.isLoadingMore].
///
/// The backend lists the month's records on working days plus its elapsed
/// working days without a record (`not_recorded`, null id), already merged
/// newest first and paginated together. Nothing is synthesised here: which
/// days count is decided by the backend's working-day rules alone.

abstract class _$AttendanceHistoryNotifier
    extends $AsyncNotifier<AttendanceHistoryState> {
  late final _$args = ref.$arg as String;
  String get month => _$args;

  FutureOr<AttendanceHistoryState> build(String month);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<AttendanceHistoryState>, AttendanceHistoryState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<AttendanceHistoryState>,
                AttendanceHistoryState
              >,
              AsyncValue<AttendanceHistoryState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
