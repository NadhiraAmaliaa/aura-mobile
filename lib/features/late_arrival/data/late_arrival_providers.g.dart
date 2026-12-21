// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'late_arrival_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Retrofit Izin Datang Terlambat client bound to the shared Dio instance.

@ProviderFor(lateArrivalApi)
final lateArrivalApiProvider = LateArrivalApiProvider._();

/// Retrofit Izin Datang Terlambat client bound to the shared Dio instance.

final class LateArrivalApiProvider
    extends $FunctionalProvider<LateArrivalApi, LateArrivalApi, LateArrivalApi>
    with $Provider<LateArrivalApi> {
  /// Retrofit Izin Datang Terlambat client bound to the shared Dio instance.
  LateArrivalApiProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lateArrivalApiProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lateArrivalApiHash();

  @$internal
  @override
  $ProviderElement<LateArrivalApi> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LateArrivalApi create(Ref ref) {
    return lateArrivalApi(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LateArrivalApi value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LateArrivalApi>(value),
    );
  }
}

String _$lateArrivalApiHash() => r'5f59f996f39a596eba914b4e4b93091aca6636cc';

/// The Izin Datang Terlambat repository seam consumed by the presentation
/// layer. Submissions go through [lateArrivalUploadDio].

@ProviderFor(lateArrivalRepository)
final lateArrivalRepositoryProvider = LateArrivalRepositoryProvider._();

/// The Izin Datang Terlambat repository seam consumed by the presentation
/// layer. Submissions go through [lateArrivalUploadDio].

final class LateArrivalRepositoryProvider
    extends
        $FunctionalProvider<
          LateArrivalRepository,
          LateArrivalRepository,
          LateArrivalRepository
        >
    with $Provider<LateArrivalRepository> {
  /// The Izin Datang Terlambat repository seam consumed by the presentation
  /// layer. Submissions go through [lateArrivalUploadDio].
  LateArrivalRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lateArrivalRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lateArrivalRepositoryHash();

  @$internal
  @override
  $ProviderElement<LateArrivalRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  LateArrivalRepository create(Ref ref) {
    return lateArrivalRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LateArrivalRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LateArrivalRepository>(value),
    );
  }
}

String _$lateArrivalRepositoryHash() =>
    r'451ac619f8eda3628182fc0b7c597a1e4c01635a';
