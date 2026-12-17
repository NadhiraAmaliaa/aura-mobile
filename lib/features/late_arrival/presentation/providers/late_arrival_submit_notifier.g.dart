// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'late_arrival_submit_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Drives an Izin Datang Terlambat (IDT) submission.
///
/// Submission is online only (no queue). Before sending, today's still-queued
/// attendance is flushed: a valid check-in captured offline before the notice
/// must reach the server first, and while it cannot, the notice is refused
/// (the backend would also keep such a capture valid, see decision B4).
/// Today's cached snapshot then short-circuits a notice that already exists or
/// a check-in that is already recorded.
///
/// After a successful submission the notice is written into the owner's
/// cached dashboard right away, so the offline check-in lock holds across app
/// restarts even if no screen refreshes. A timeout / connection loss / 5xx
/// never resubmits blindly: the dashboard is asked whether the notice was
/// stored, and a stored notice counts as success. When the server cannot be
/// reached at all, the notice may already be stored, so a provisional
/// (unconfirmed) notice is cached: it keeps the offline check-in lock from
/// the moment the notice was sent, until an online dashboard load confirms or
/// clears it. The backend allows one notice per day (409), so retries can
/// never create a duplicate.
///
/// Kept alive because the form only calls [submit] via `ref.read`; an
/// auto-dispose provider would be torn down during the awaited request.

@ProviderFor(LateArrivalSubmitNotifier)
final lateArrivalSubmitProvider = LateArrivalSubmitNotifierProvider._();

/// Drives an Izin Datang Terlambat (IDT) submission.
///
/// Submission is online only (no queue). Before sending, today's still-queued
/// attendance is flushed: a valid check-in captured offline before the notice
/// must reach the server first, and while it cannot, the notice is refused
/// (the backend would also keep such a capture valid, see decision B4).
/// Today's cached snapshot then short-circuits a notice that already exists or
/// a check-in that is already recorded.
///
/// After a successful submission the notice is written into the owner's
/// cached dashboard right away, so the offline check-in lock holds across app
/// restarts even if no screen refreshes. A timeout / connection loss / 5xx
/// never resubmits blindly: the dashboard is asked whether the notice was
/// stored, and a stored notice counts as success. When the server cannot be
/// reached at all, the notice may already be stored, so a provisional
/// (unconfirmed) notice is cached: it keeps the offline check-in lock from
/// the moment the notice was sent, until an online dashboard load confirms or
/// clears it. The backend allows one notice per day (409), so retries can
/// never create a duplicate.
///
/// Kept alive because the form only calls [submit] via `ref.read`; an
/// auto-dispose provider would be torn down during the awaited request.
final class LateArrivalSubmitNotifierProvider
    extends $AsyncNotifierProvider<LateArrivalSubmitNotifier, void> {
  /// Drives an Izin Datang Terlambat (IDT) submission.
  ///
  /// Submission is online only (no queue). Before sending, today's still-queued
  /// attendance is flushed: a valid check-in captured offline before the notice
  /// must reach the server first, and while it cannot, the notice is refused
  /// (the backend would also keep such a capture valid, see decision B4).
  /// Today's cached snapshot then short-circuits a notice that already exists or
  /// a check-in that is already recorded.
  ///
  /// After a successful submission the notice is written into the owner's
  /// cached dashboard right away, so the offline check-in lock holds across app
  /// restarts even if no screen refreshes. A timeout / connection loss / 5xx
  /// never resubmits blindly: the dashboard is asked whether the notice was
  /// stored, and a stored notice counts as success. When the server cannot be
  /// reached at all, the notice may already be stored, so a provisional
  /// (unconfirmed) notice is cached: it keeps the offline check-in lock from
  /// the moment the notice was sent, until an online dashboard load confirms or
  /// clears it. The backend allows one notice per day (409), so retries can
  /// never create a duplicate.
  ///
  /// Kept alive because the form only calls [submit] via `ref.read`; an
  /// auto-dispose provider would be torn down during the awaited request.
  LateArrivalSubmitNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lateArrivalSubmitProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lateArrivalSubmitNotifierHash();

  @$internal
  @override
  LateArrivalSubmitNotifier create() => LateArrivalSubmitNotifier();
}

String _$lateArrivalSubmitNotifierHash() =>
    r'0c42ed7e9146d964068ebc328413141e554b0715';

/// Drives an Izin Datang Terlambat (IDT) submission.
///
/// Submission is online only (no queue). Before sending, today's still-queued
/// attendance is flushed: a valid check-in captured offline before the notice
/// must reach the server first, and while it cannot, the notice is refused
/// (the backend would also keep such a capture valid, see decision B4).
/// Today's cached snapshot then short-circuits a notice that already exists or
/// a check-in that is already recorded.
///
/// After a successful submission the notice is written into the owner's
/// cached dashboard right away, so the offline check-in lock holds across app
/// restarts even if no screen refreshes. A timeout / connection loss / 5xx
/// never resubmits blindly: the dashboard is asked whether the notice was
/// stored, and a stored notice counts as success. When the server cannot be
/// reached at all, the notice may already be stored, so a provisional
/// (unconfirmed) notice is cached: it keeps the offline check-in lock from
/// the moment the notice was sent, until an online dashboard load confirms or
/// clears it. The backend allows one notice per day (409), so retries can
/// never create a duplicate.
///
/// Kept alive because the form only calls [submit] via `ref.read`; an
/// auto-dispose provider would be torn down during the awaited request.

abstract class _$LateArrivalSubmitNotifier extends $AsyncNotifier<void> {
  FutureOr<void> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<void>, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<void>, void>,
              AsyncValue<void>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
