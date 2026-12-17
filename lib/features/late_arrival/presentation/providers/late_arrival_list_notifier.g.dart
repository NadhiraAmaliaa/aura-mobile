// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'late_arrival_list_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// A simple, online-only history of the intern's own notices (decision T4),
/// newest first. There is no local cache: today's notice for the offline lock
/// lives in the cached dashboard instead. A failed first page surfaces as an
/// error; a failed next page keeps what is loaded.

@ProviderFor(LateArrivalListNotifier)
final lateArrivalListProvider = LateArrivalListNotifierProvider._();

/// A simple, online-only history of the intern's own notices (decision T4),
/// newest first. There is no local cache: today's notice for the offline lock
/// lives in the cached dashboard instead. A failed first page surfaces as an
/// error; a failed next page keeps what is loaded.
final class LateArrivalListNotifierProvider
    extends
        $AsyncNotifierProvider<LateArrivalListNotifier, LateArrivalListState> {
  /// A simple, online-only history of the intern's own notices (decision T4),
  /// newest first. There is no local cache: today's notice for the offline lock
  /// lives in the cached dashboard instead. A failed first page surfaces as an
  /// error; a failed next page keeps what is loaded.
  LateArrivalListNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lateArrivalListProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lateArrivalListNotifierHash();

  @$internal
  @override
  LateArrivalListNotifier create() => LateArrivalListNotifier();
}

String _$lateArrivalListNotifierHash() =>
    r'86e75b4d72c4e7d0e37b65021dd8fc7fa88a8666';

/// A simple, online-only history of the intern's own notices (decision T4),
/// newest first. There is no local cache: today's notice for the offline lock
/// lives in the cached dashboard instead. A failed first page surfaces as an
/// error; a failed next page keeps what is loaded.

abstract class _$LateArrivalListNotifier
    extends $AsyncNotifier<LateArrivalListState> {
  FutureOr<LateArrivalListState> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<LateArrivalListState>, LateArrivalListState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<LateArrivalListState>,
                LateArrivalListState
              >,
              AsyncValue<LateArrivalListState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
