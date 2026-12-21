import 'dart:async';

import 'package:aura_mobile/app/bootstrap/offline_bootstrap_provider.dart';
import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/features/attendance/data/attendance_providers.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/local/dashboard_cache_store.dart';
import 'package:aura_mobile/features/attendance/data/local/office_config_cache_store.dart';
import 'package:aura_mobile/features/attendance/data/local/offline_providers.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:aura_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// In-memory dashboard cache keyed by user id, so per-user scoping can be
/// asserted.
class _FakeDashboardCache implements DashboardCacheStore {
  final Map<int, AttendanceDashboardModel> byUser = {};

  @override
  Future<AttendanceDashboardModel?> read(int userId) async => byUser[userId];

  @override
  Future<void> save(int userId, AttendanceDashboardModel dashboard) async {
    byUser[userId] = dashboard;
  }
}

/// In-memory office cache (global — shared across users).
class _FakeOfficeCache implements OfficeConfigCacheStore {
  List<AttendanceLocationModel> offices = const [];
  bool initialized = false;

  @override
  Future<List<AttendanceLocationModel>> all() async => offices;

  @override
  Future<bool> isInitialized() async => initialized;

  @override
  Future<void> replaceAll(List<AttendanceLocationModel> offices) async {
    this.offices = offices;
    initialized = true;
  }
}

/// A repository with scripted `dashboard`/`locations` results and call counts.
class _FakeAttendanceRepository implements AttendanceRepository {
  _FakeAttendanceRepository({
    required this.dashboardResult,
    required this.locationsResult,
  });

  ApiResult<AttendanceDashboardModel> dashboardResult;
  ApiResult<List<AttendanceLocationModel>> locationsResult;
  int dashboardCalls = 0;
  int locationsCalls = 0;

  /// When set, `dashboard()` waits here so an in-flight attempt is observable.
  Completer<void>? gate;

  @override
  Future<ApiResult<AttendanceDashboardModel>> dashboard({String? month}) async {
    dashboardCalls++;
    await gate?.future;
    return dashboardResult;
  }

  @override
  Future<ApiResult<List<AttendanceLocationModel>>> locations() async {
    locationsCalls++;
    return locationsResult;
  }

  @override
  Future<ApiResult<AttendanceHistoryModel>> history({
    int? page,
    int? perPage,
    String? month,
  }) => throw UnimplementedError();

  @override
  Future<ApiResult<AttendanceModel>> syncEvent(AttendanceQueueEntry entry) =>
      throw UnimplementedError();
}

const _dashboard = AttendanceDashboardModel(
  today: AttendanceTodayModel(
    date: '2026-07-12',
    isWorkingDay: true,
    workHours: WorkHoursModel(start: '08:00', end: '17:00'),
  ),
  summary: MonthlySummaryModel(month: '2026-07'),
);

const _offices = [
  AttendanceLocationModel(
    id: 1,
    name: 'Kantor Pusat',
    latitude: -6.2,
    longitude: 106.8,
    radius: 100,
  ),
];

ProviderContainer _container({
  required _FakeAttendanceRepository repository,
  required _FakeDashboardCache dashboardCache,
  required _FakeOfficeCache officeCache,
  int? userId = 7,
}) {
  return ProviderContainer.test(
    retry: (_, _) => null,
    overrides: [
      currentUserIdProvider.overrideWithValue(userId),
      attendanceRepositoryProvider.overrideWithValue(repository),
      dashboardCacheStoreProvider.overrideWith((ref) async => dashboardCache),
      officeConfigCacheStoreProvider.overrideWith((ref) async => officeCache),
    ],
  );
}

void main() {
  group('OfflineBootstrap', () {
    test('fetches and persists the minimum dataset for the user', () async {
      final repository = _FakeAttendanceRepository(
        dashboardResult: const Success(_dashboard),
        locationsResult: const Success(_offices),
      );
      final dashboardCache = _FakeDashboardCache();
      final officeCache = _FakeOfficeCache();
      final container = _container(
        repository: repository,
        dashboardCache: dashboardCache,
        officeCache: officeCache,
      );

      await container.read(offlineBootstrapProvider.future);

      expect(dashboardCache.byUser[7], _dashboard);
      expect(officeCache.offices, _offices);
      expect(repository.dashboardCalls, 1);
      expect(repository.locationsCalls, 1);
    });

    test('is a no-op fetch when the dataset is already cached', () async {
      final repository = _FakeAttendanceRepository(
        dashboardResult: Failure(const NetworkException()),
        locationsResult: Failure(const NetworkException()),
      );
      final dashboardCache = _FakeDashboardCache()..byUser[7] = _dashboard;
      final officeCache = _FakeOfficeCache()
        ..offices = _offices
        ..initialized = true;
      final container = _container(
        repository: repository,
        dashboardCache: dashboardCache,
        officeCache: officeCache,
      );

      // Resolves ready without any network — an offline cold start.
      await container.read(offlineBootstrapProvider.future);

      expect(repository.dashboardCalls, 0);
      expect(repository.locationsCalls, 0);
    });

    // App start never touches a cached snapshot, so today's Izin Datang
    // Terlambat notice (the offline check-in lock) survives it. Screens stay
    // behind the splash until this bootstrap is ready, so a notice cannot be
    // submitted while it runs either.
    test('keeps a cached Izin Datang Terlambat notice on app start', () async {
      const notice = LateArrivalNoticeModel(
        id: 9,
        date: '2026-07-12',
        reason: 'Ban motor bocor di jalan.',
        submittedAt: '2026-07-12T07:40:00+07:00',
      );
      final cached = _dashboard.copyWith(
        today: _dashboard.today.copyWith(lateArrivalNotice: notice),
      );
      final repository = _FakeAttendanceRepository(
        // Online, with a payload lacking the notice: still not fetched.
        dashboardResult: const Success(_dashboard),
        locationsResult: const Success(_offices),
      );
      final dashboardCache = _FakeDashboardCache()..byUser[7] = cached;
      final officeCache = _FakeOfficeCache()
        ..offices = _offices
        ..initialized = true;
      final container = _container(
        repository: repository,
        dashboardCache: dashboardCache,
        officeCache: officeCache,
      );

      await container.read(offlineBootstrapProvider.future);

      expect(repository.dashboardCalls, 0);
      expect(dashboardCache.byUser[7]!.today.lateArrivalNotice, notice);
    });

    test('surfaces an error when the dashboard fetch fails', () async {
      final repository = _FakeAttendanceRepository(
        dashboardResult: Failure(const NetworkException()),
        locationsResult: const Success(_offices),
      );
      final container = _container(
        repository: repository,
        dashboardCache: _FakeDashboardCache(),
        officeCache: _FakeOfficeCache(),
      );
      final sub = container.listen(offlineBootstrapProvider, (_, _) {});
      addTearDown(sub.close);

      await expectLater(
        container.read(offlineBootstrapProvider.future),
        throwsA(isA<NetworkException>()),
      );
      expect(container.read(offlineBootstrapProvider).hasError, isTrue);
    });

    test('surfaces an error when the office fetch fails', () async {
      final repository = _FakeAttendanceRepository(
        dashboardResult: const Success(_dashboard),
        locationsResult: Failure(const RequestTimeoutException()),
      );
      final container = _container(
        repository: repository,
        dashboardCache: _FakeDashboardCache(),
        officeCache: _FakeOfficeCache(),
      );
      final sub = container.listen(offlineBootstrapProvider, (_, _) {});
      addTearDown(sub.close);

      await expectLater(
        container.read(offlineBootstrapProvider.future),
        throwsA(isA<RequestTimeoutException>()),
      );
    });

    test('is a ready no-op when unauthenticated', () async {
      final repository = _FakeAttendanceRepository(
        dashboardResult: Failure(const NetworkException()),
        locationsResult: Failure(const NetworkException()),
      );
      final container = _container(
        repository: repository,
        dashboardCache: _FakeDashboardCache(),
        officeCache: _FakeOfficeCache(),
        userId: null,
      );

      await container.read(offlineBootstrapProvider.future);

      expect(repository.dashboardCalls, 0);
      expect(repository.locationsCalls, 0);
      expect(container.read(offlineBootstrapProvider).hasValue, isTrue);
    });

    test('retry re-runs and recovers after a transient failure', () async {
      final repository = _FakeAttendanceRepository(
        dashboardResult: Failure(const NetworkException()),
        locationsResult: const Success(_offices),
      );
      final dashboardCache = _FakeDashboardCache();
      final container = _container(
        repository: repository,
        dashboardCache: dashboardCache,
        officeCache: _FakeOfficeCache(),
      );
      final sub = container.listen(offlineBootstrapProvider, (_, _) {});
      addTearDown(sub.close);

      await expectLater(
        container.read(offlineBootstrapProvider.future),
        throwsA(isA<NetworkException>()),
      );

      // Connectivity restored — the next attempt succeeds.
      repository.dashboardResult = const Success(_dashboard);
      await container.read(offlineBootstrapProvider.notifier).retry();

      expect(container.read(offlineBootstrapProvider).hasError, isFalse);
      expect(dashboardCache.byUser[7], _dashboard);
    });

    test(
      'a successful empty office response completes the bootstrap',
      () async {
        // Fresh install: nothing cached, admin has configured no active office.
        final repository = _FakeAttendanceRepository(
          dashboardResult: const Success(_dashboard),
          locationsResult: const Success([]),
        );
        final officeCache = _FakeOfficeCache();
        final container = _container(
          repository: repository,
          dashboardCache: _FakeDashboardCache(),
          officeCache: officeCache,
        );

        // The empty-but-valid config must not block entry to the app.
        await container.read(offlineBootstrapProvider.future);

        expect(container.read(offlineBootstrapProvider).hasError, isFalse);
        expect(repository.locationsCalls, 1);
        expect(officeCache.offices, isEmpty);
        // Recorded as initialized so a later offline launch stays ready.
        expect(await officeCache.isInitialized(), isTrue);
      },
    );

    test(
      'a never-initialized cache with an unreachable backend fails for retry',
      () async {
        final repository = _FakeAttendanceRepository(
          dashboardResult: const Success(_dashboard),
          locationsResult: Failure(const NetworkException()),
        );
        final container = _container(
          repository: repository,
          dashboardCache: _FakeDashboardCache(),
          officeCache: _FakeOfficeCache(),
        );
        final sub = container.listen(offlineBootstrapProvider, (_, _) {});
        addTearDown(sub.close);

        await expectLater(
          container.read(offlineBootstrapProvider.future),
          throwsA(isA<NetworkException>()),
        );
      },
    );

    test(
      'an initialized empty cache stays ready when the backend is unreachable',
      () async {
        // A prior successful empty response left the office cache initialized...
        final repository = _FakeAttendanceRepository(
          dashboardResult: const Success(_dashboard),
          locationsResult: Failure(const NetworkException()),
        );
        final officeCache = _FakeOfficeCache()..initialized = true;
        final container = _container(
          repository: repository,
          dashboardCache: _FakeDashboardCache(),
          officeCache: officeCache,
        );

        // ...so an offline launch resolves ready without re-fetching offices.
        await container.read(offlineBootstrapProvider.future);

        expect(container.read(offlineBootstrapProvider).hasError, isFalse);
        expect(repository.locationsCalls, 0);
        expect(officeCache.offices, isEmpty);
        expect(await officeCache.isInitialized(), isTrue);
      },
    );

    test('fetches the dashboard and the offices at the same time', () async {
      final repository = _FakeAttendanceRepository(
        dashboardResult: const Success(_dashboard),
        locationsResult: const Success(_offices),
      )..gate = Completer();
      final officeCache = _FakeOfficeCache();
      final container = _container(
        repository: repository,
        dashboardCache: _FakeDashboardCache(),
        officeCache: officeCache,
      );
      final ready = container.read(offlineBootstrapProvider.future);
      await pumpEventQueue();

      // The dashboard is still on its way; the offices did not wait for it.
      expect(repository.dashboardCalls, 1);
      expect(repository.locationsCalls, 1);
      expect(officeCache.initialized, isTrue);
      expect(container.read(offlineBootstrapProvider).isLoading, isTrue);

      repository.gate!.complete();
      expect(await ready, 7);
    });
  });

  group('Readiness (isOfflineBootstrapReady)', () {
    test('resolves to the prepared user and is ready only for them', () async {
      final container = _container(
        repository: _FakeAttendanceRepository(
          dashboardResult: const Success(_dashboard),
          locationsResult: const Success(_offices),
        ),
        dashboardCache: _FakeDashboardCache(),
        officeCache: _FakeOfficeCache(),
      );

      expect(await container.read(offlineBootstrapProvider.future), 7);

      final state = container.read(offlineBootstrapProvider);
      expect(isOfflineBootstrapReady(state, userId: 7), isTrue);
      expect(isOfflineBootstrapReady(state, userId: 8), isFalse);
    });

    test('a signed-out result never counts as ready for a session', () async {
      final container = _container(
        repository: _FakeAttendanceRepository(
          dashboardResult: Failure(const NetworkException()),
          locationsResult: Failure(const NetworkException()),
        ),
        dashboardCache: _FakeDashboardCache(),
        officeCache: _FakeOfficeCache(),
        userId: null,
      );

      expect(await container.read(offlineBootstrapProvider.future), isNull);

      // Exactly what a redirect sees if it runs before the bootstrap has been
      // rebuilt for the user who just signed in.
      expect(
        isOfflineBootstrapReady(
          container.read(offlineBootstrapProvider),
          userId: 7,
        ),
        isFalse,
      );
    });

    test(
      'a re-run keeps the previous value but is not ready until it settles',
      () async {
        final repository = _FakeAttendanceRepository(
          dashboardResult: const Success(_dashboard),
          locationsResult: const Success(_offices),
        );
        final dashboardCache = _FakeDashboardCache();
        final container = _container(
          repository: repository,
          dashboardCache: dashboardCache,
          officeCache: _FakeOfficeCache(),
        );
        await container.read(offlineBootstrapProvider.future);

        // Force a real fetch on the re-run and hold it in flight.
        dashboardCache.byUser.clear();
        repository.gate = Completer();
        final pending = container
            .read(offlineBootstrapProvider.notifier)
            .retry();

        final inFlight = container.read(offlineBootstrapProvider);
        // Riverpod keeps the last value while loading (hasValue stays true)...
        expect(inFlight.isLoading, isTrue);
        expect(inFlight.hasValue, isTrue);
        expect(inFlight.value, 7);
        // ...which must not read as ready.
        expect(isOfflineBootstrapReady(inFlight, userId: 7), isFalse);

        repository.gate!.complete();
        await pending;
        expect(
          isOfflineBootstrapReady(
            container.read(offlineBootstrapProvider),
            userId: 7,
          ),
          isTrue,
        );
      },
    );
  });

  group('OfflineBootstrap.retry', () {
    test(
      'reads as loading despite the kept error and ignores repeats',
      () async {
        final repository = _FakeAttendanceRepository(
          dashboardResult: Failure(const NetworkException()),
          locationsResult: const Success(_offices),
        );
        final container = _container(
          repository: repository,
          dashboardCache: _FakeDashboardCache(),
          officeCache: _FakeOfficeCache(),
        );
        final sub = container.listen(offlineBootstrapProvider, (_, _) {});
        addTearDown(sub.close);
        await expectLater(
          container.read(offlineBootstrapProvider.future),
          throwsA(isA<NetworkException>()),
        );

        repository
          ..dashboardResult = const Success(_dashboard)
          ..gate = Completer();
        final notifier = container.read(offlineBootstrapProvider.notifier);
        final first = notifier.retry();
        final second = notifier.retry();
        await pumpEventQueue();

        final inFlight = container.read(offlineBootstrapProvider);
        // The previous error is kept while loading, so `isLoading` must be
        // checked before `hasError` to show progress.
        expect(inFlight.isLoading, isTrue);
        expect(inFlight.hasError, isTrue);
        expect(repository.dashboardCalls, 2, reason: 'the repeat is ignored');

        repository.gate!.complete();
        await Future.wait([first, second]);

        final settled = container.read(offlineBootstrapProvider);
        expect(settled.hasError, isFalse);
        expect(isOfflineBootstrapReady(settled, userId: 7), isTrue);
        expect(repository.dashboardCalls, 2);
      },
    );
  });
}
