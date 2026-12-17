import 'dart:async';

import 'package:aura_mobile/core/device/trusted_time_providers.dart';
import 'package:aura_mobile/core/device/trusted_time_service.dart';
import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/core/network/connectivity_providers.dart';
import 'package:aura_mobile/core/network/offline_submission.dart';
import 'package:aura_mobile/features/attendance/data/attendance_providers.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_store.dart';
import 'package:aura_mobile/features/attendance/data/local/dashboard_cache_store.dart';
import 'package:aura_mobile/features/attendance/data/local/offline_providers.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/data/sync/attendance_sync_service.dart';
import 'package:aura_mobile/features/attendance/data/sync/sync_providers.dart';
import 'package:aura_mobile/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:aura_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:aura_mobile/features/late_arrival/data/late_arrival_providers.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_models.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_submission.dart';
import 'package:aura_mobile/features/late_arrival/data/repositories/late_arrival_repository.dart';
import 'package:aura_mobile/features/late_arrival/presentation/providers/late_arrival_submit_notifier.dart';
import 'package:aura_mobile/shared/utils/captured_at.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _userId = 7;
const _todayKey = '2026-07-12';
const _submission = LateArrivalSubmission(reason: 'Ban motor bocor di jalan.');

const _notice = LateArrivalNoticeModel(
  id: 9,
  date: _todayKey,
  reason: 'Ban motor bocor di jalan.',
  submittedAt: '2026-07-12T07:40:00+07:00',
);

AttendanceDashboardModel _dashboard({
  String date = _todayKey,
  LateArrivalNoticeModel? notice,
  AttendanceModel? attendance,
}) => AttendanceDashboardModel(
  today: AttendanceTodayModel(
    date: date,
    isWorkingDay: true,
    workHours: const WorkHoursModel(start: '08:00', end: '17:00'),
    attendance: attendance,
    lateArrivalNotice: notice,
  ),
  summary: const MonthlySummaryModel(month: '2026-07', hadir: 3),
);

const _checkIn = AttendanceModel(
  id: 1,
  attendanceDate: _todayKey,
  checkInTime: '07:20',
  status: 'present',
  statusLabel: 'Hadir',
  workMode: 'wfo',
);

/// A check-in queued offline at [at] on the device clock (sent with the
/// device offset, like a real capture).
AttendanceQueueEntry _queued(DateTime at) => AttendanceQueueEntry(
  clientEventId: 'ci-${at.toIso8601String()}',
  userId: _userId,
  type: AttendanceEventType.checkIn,
  workMode: 'wfo',
  capturedAt: formatCapturedAt(at),
  createdAt: at,
);

class _FakeConnectivity implements Connectivity {
  _FakeConnectivity({required this.connected});

  final bool connected;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async =>
      connected ? [ConnectivityResult.wifi] : [ConnectivityResult.none];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

class _FakeDashboardCache implements DashboardCacheStore {
  _FakeDashboardCache([AttendanceDashboardModel? seed]) {
    if (seed != null) byUser[_userId] = seed;
  }

  final Map<int, AttendanceDashboardModel> byUser = {};

  @override
  Future<AttendanceDashboardModel?> read(int userId) async => byUser[userId];

  @override
  Future<void> save(int userId, AttendanceDashboardModel dashboard) async =>
      byUser[userId] = dashboard;
}

/// A queue holding [entries]; only reads are exercised.
class _FakeQueueStore implements AttendanceQueueStore {
  _FakeQueueStore([List<AttendanceQueueEntry>? entries])
    : entries = [...?entries];

  final List<AttendanceQueueEntry> entries;

  @override
  Future<List<AttendanceQueueEntry>> allEntries(int userId) async =>
      entries.where((e) => e.userId == userId).toList();

  @override
  Future<List<AttendanceQueueEntry>> pendingEntries(int userId) async => entries
      .where((e) => e.userId == userId && e.status == QueuedEventStatus.pending)
      .toList();

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// A sync service whose flush either delivers every pending entry (and folds
/// the server record into the cache, like the real service) or stays offline.
class _FakeSyncService extends AttendanceSyncService {
  _FakeSyncService(this.queue, this.cache, {required this.delivers})
    : super(queue, _UnusedAttendanceRepository());

  final _FakeQueueStore queue;
  final _FakeDashboardCache cache;
  final bool delivers;
  int flushes = 0;

  @override
  Future<SyncSummary> flush(int userId) async {
    flushes++;
    final pending = await queue.pendingEntries(userId);
    if (!delivers) {
      return SyncSummary(synced: 0, rejected: 0, stillPending: pending.length);
    }
    for (final entry in pending) {
      final index = queue.entries.indexOf(entry);
      queue.entries[index] = entry.copyWith(status: QueuedEventStatus.synced);
    }
    final cached = cache.byUser[userId];
    if (cached != null) {
      cache.byUser[userId] = cached.copyWith(
        today: cached.today.copyWith(attendance: _checkIn),
      );
    }
    return SyncSummary(synced: pending.length, rejected: 0, stillPending: 0);
  }
}

class _UnusedAttendanceRepository implements AttendanceRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// The dashboard source used to reconcile with the server.
class _FakeAttendanceRepository implements AttendanceRepository {
  _FakeAttendanceRepository(this.dashboardResult);

  ApiResult<AttendanceDashboardModel> dashboardResult;
  int dashboardCalls = 0;

  @override
  Future<ApiResult<AttendanceDashboardModel>> dashboard({String? month}) async {
    dashboardCalls++;
    return dashboardResult;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeLateArrivalRepository implements LateArrivalRepository {
  _FakeLateArrivalRepository(this.result, {this.gate});

  final ApiResult<LateArrivalNoticeModel> result;

  /// When set, [submit] waits for it (to overlap two submissions).
  final Completer<void>? gate;
  int submits = 0;

  @override
  Future<ApiResult<LateArrivalNoticeModel>> submit(
    LateArrivalSubmission submission,
  ) async {
    submits++;
    await gate?.future;
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FixedTrustedTime implements TrustedTimeService {
  @override
  Future<DateTime> now() async => DateTime(2026, 7, 12, 7, 40);

  @override
  Future<bool> get isAvailable async => true;

  @override
  Future<void> setAnchor(DateTime serverTimeUtc) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Harness {
  _Harness({
    required ApiResult<LateArrivalNoticeModel> submitResult,
    ApiResult<AttendanceDashboardModel>? serverDashboard,
    AttendanceDashboardModel? cached,
    List<AttendanceQueueEntry>? queued,
    bool flushDelivers = true,
    bool connected = true,
    Completer<void>? gate,
  }) : lateArrival = _FakeLateArrivalRepository(submitResult, gate: gate),
       attendance = _FakeAttendanceRepository(
         serverDashboard ??
             const Failure(NetworkException(message: 'server unreachable')),
       ),
       cache = _FakeDashboardCache(cached),
       queue = _FakeQueueStore(queued) {
    sync = _FakeSyncService(queue, cache, delivers: flushDelivers);
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        currentUserIdProvider.overrideWithValue(_userId),
        connectivityProvider.overrideWithValue(
          _FakeConnectivity(connected: connected),
        ),
        connectivityChangesProvider.overrideWith((ref) => const Stream.empty()),
        trustedTimeServiceProvider.overrideWith(
          (ref) async => _FixedTrustedTime(),
        ),
        lateArrivalRepositoryProvider.overrideWithValue(lateArrival),
        attendanceRepositoryProvider.overrideWithValue(attendance),
        dashboardCacheStoreProvider.overrideWith((ref) async => cache),
        attendanceQueueStoreProvider.overrideWith((ref) async => queue),
        attendanceSyncServiceProvider.overrideWith((ref) async => sync),
      ],
    );
  }

  final _FakeLateArrivalRepository lateArrival;
  final _FakeAttendanceRepository attendance;
  final _FakeDashboardCache cache;
  final _FakeQueueStore queue;
  late final _FakeSyncService sync;
  late final ProviderContainer container;

  Future<ApiResult<LateArrivalNoticeModel>> submit() =>
      container.read(lateArrivalSubmitProvider.notifier).submit(_submission);

  LateArrivalNoticeModel? get cachedNotice =>
      cache.byUser[_userId]?.today.lateArrivalNotice;
}

String? _message(ApiResult<LateArrivalNoticeModel> result) => switch (result) {
  Failure(:final exception) => exception.message,
  Success() => null,
};

void main() {
  group('LateArrivalSubmitNotifier', () {
    test('is online only and never sends offline', () async {
      final h = _Harness(
        submitResult: const Success(_notice),
        connected: false,
      );
      addTearDown(h.container.dispose);

      final result = await h.submit();

      expect(_message(result), offlineSubmissionMessage);
      expect(h.lateArrival.submits, 0);
    });

    test(
      "writes the accepted notice into today's cached snapshot at once",
      () async {
        final h = _Harness(
          submitResult: const Success(_notice),
          cached: _dashboard(),
        );
        addTearDown(h.container.dispose);

        final result = await h.submit();

        expect(result, isA<Success<LateArrivalNoticeModel>>());
        expect(h.lateArrival.submits, 1);
        // The offline lock now survives a restart without any refresh...
        expect(h.cachedNotice, _notice);
        // ...and the rest of the snapshot is kept.
        expect(h.cache.byUser[_userId]!.summary.hadir, 3);
        expect(h.attendance.dashboardCalls, 0);
      },
    );

    test(
      'caches a fresh snapshot when the cached one is for another day',
      () async {
        final h = _Harness(
          submitResult: const Success(_notice),
          cached: _dashboard(date: '2026-07-11'),
          serverDashboard: Success(_dashboard(notice: _notice)),
        );
        addTearDown(h.container.dispose);

        await h.submit();

        expect(h.attendance.dashboardCalls, 1);
        expect(h.cache.byUser[_userId]!.today.date, _todayKey);
        expect(h.cachedNotice, _notice);
      },
    );

    test(
      "sends today's queued check-in first and then refuses the notice",
      () async {
        final h = _Harness(
          submitResult: const Success(_notice),
          cached: _dashboard(),
          queued: [_queued(DateTime(2026, 7, 12, 7, 20))],
        );
        addTearDown(h.container.dispose);

        final result = await h.submit();

        expect(h.sync.flushes, 1);
        expect(h.queue.entries.single.status, QueuedEventStatus.synced);
        expect(_message(result), lateArrivalAlreadyCheckedInMessage);
        expect(h.lateArrival.submits, 0);
      },
    );

    test(
      "refuses while today's queued check-in cannot be sent, and keeps it",
      () async {
        final queued = _queued(DateTime(2026, 7, 12, 7, 20));
        final h = _Harness(
          submitResult: const Success(_notice),
          cached: _dashboard(),
          queued: [queued],
          flushDelivers: false,
        );
        addTearDown(h.container.dispose);

        final result = await h.submit();

        expect(_message(result), lateArrivalPendingAttendanceMessage);
        expect(h.lateArrival.submits, 0);
        // The valid offline capture is untouched and still queued.
        expect(h.queue.entries, [queued]);
      },
    );

    test(
      "an older day's queued capture does not hold today's notice",
      () async {
        final h = _Harness(
          submitResult: const Success(_notice),
          cached: _dashboard(),
          queued: [_queued(DateTime(2026, 7, 10, 7, 20))],
          flushDelivers: false,
        );
        addTearDown(h.container.dispose);

        final result = await h.submit();

        expect(result, isA<Success<LateArrivalNoticeModel>>());
        expect(h.sync.flushes, 0);
      },
    );

    test('a notice already cached for today is not sent again', () async {
      final h = _Harness(
        submitResult: const Success(_notice),
        cached: _dashboard(notice: _notice),
      );
      addTearDown(h.container.dispose);

      final result = await h.submit();

      expect(_message(result), lateArrivalAlreadySubmittedMessage);
      expect(h.lateArrival.submits, 0);
    });

    test(
      'a timeout whose notice was stored counts as success, without resending',
      () async {
        final h = _Harness(
          submitResult: const Failure(RequestTimeoutException()),
          cached: _dashboard(),
          serverDashboard: Success(_dashboard(notice: _notice)),
        );
        addTearDown(h.container.dispose);

        final result = await h.submit();

        expect(result, isA<Success<LateArrivalNoticeModel>>());
        expect((result as Success<LateArrivalNoticeModel>).data, _notice);
        expect(h.lateArrival.submits, 1);
        expect(h.cachedNotice, _notice);
      },
    );

    test(
      'a reachable server without the notice means it was not stored',
      () async {
        final h = _Harness(
          submitResult: const Failure(NetworkException()),
          cached: _dashboard(),
          serverDashboard: Success(_dashboard()),
        );
        addTearDown(h.container.dispose);

        final result = await h.submit();

        expect(_message(result), lateArrivalNotStoredMessage);
        expect(h.lateArrival.submits, 1);
        // No lock: the server says there is no notice.
        expect(h.cachedNotice, isNull);
      },
    );

    // The server accepted the notice, but the device lost its connection
    // before the confirmation (and cannot reach the server to ask).
    test(
      'an unreachable server caches a provisional notice that locks',
      () async {
        final h = _Harness(
          submitResult: const Failure(RequestTimeoutException()),
          cached: _dashboard(),
        );
        addTearDown(h.container.dispose);

        final result = await h.submit();

        expect(_message(result), lateArrivalUnconfirmedMessage);
        expect(h.lateArrival.submits, 1);
        final provisional = h.cachedNotice!;
        expect(provisional.unconfirmed, isTrue);
        expect(provisional.date, _todayKey);
        expect(provisional.reason, _submission.reason);
        // Bounded by the send time (trusted 07:40): earlier captures stay valid.
        expect(
          provisional.submittedAt,
          formatCapturedAt(DateTime(2026, 7, 12, 7, 40)),
        );
      },
    );

    test('a 5xx with an unreachable server also locks provisionally', () async {
      final h = _Harness(
        submitResult: const Failure(
          ServerException(message: 'Server Error', statusCode: 502),
        ),
        cached: _dashboard(),
      );
      addTearDown(h.container.dispose);

      final result = await h.submit();

      expect(_message(result), lateArrivalUnconfirmedMessage);
      expect(h.cachedNotice?.unconfirmed, isTrue);
    });

    test(
      'a later unconfirmed attempt keeps the earlier provisional notice',
      () async {
        final earlier = LateArrivalNoticeModel(
          id: 0,
          date: _todayKey,
          reason: 'Percobaan pertama.',
          submittedAt: formatCapturedAt(DateTime(2026, 7, 12, 7, 30)),
          unconfirmed: true,
        );
        final h = _Harness(
          submitResult: const Failure(RequestTimeoutException()),
          cached: _dashboard(notice: earlier),
        );
        addTearDown(h.container.dispose);

        await h.submit();

        // The lock keeps starting at the first send (07:30), not 07:40.
        expect(h.cachedNotice, earlier);
      },
    );

    test(
      'a provisional notice does not block sending again, and success confirms it',
      () async {
        final h = _Harness(
          submitResult: const Success(_notice),
          cached: _dashboard(
            notice: LateArrivalNoticeModel(
              id: 0,
              date: _todayKey,
              reason: 'Percobaan pertama.',
              submittedAt: formatCapturedAt(DateTime(2026, 7, 12, 7, 30)),
              unconfirmed: true,
            ),
          ),
        );
        addTearDown(h.container.dispose);

        final result = await h.submit();

        expect(result, isA<Success<LateArrivalNoticeModel>>());
        expect(h.lateArrival.submits, 1);
        expect(h.cachedNotice, _notice);
        expect(h.cachedNotice!.unconfirmed, isFalse);
      },
    );

    test(
      'resending after a provisional notice that was in fact stored resolves it',
      () async {
        const conflict = ServerException(
          message: 'Anda sudah mengajukan Izin Datang Terlambat hari ini.',
          statusCode: 409,
        );
        final h = _Harness(
          submitResult: const Failure(conflict),
          cached: _dashboard(
            notice: LateArrivalNoticeModel(
              id: 0,
              date: _todayKey,
              reason: 'Percobaan pertama.',
              submittedAt: formatCapturedAt(DateTime(2026, 7, 12, 7, 30)),
              unconfirmed: true,
            ),
          ),
          serverDashboard: Success(_dashboard(notice: _notice)),
        );
        addTearDown(h.container.dispose);

        final result = await h.submit();

        expect(_message(result), conflict.message);
        // The server's confirmed notice replaces the provisional one.
        expect(h.cachedNotice, _notice);
      },
    );

    test('a 5xx whose notice was stored counts as success', () async {
      final h = _Harness(
        submitResult: const Failure(
          ServerException(message: 'Server Error', statusCode: 500),
        ),
        cached: _dashboard(),
        serverDashboard: Success(_dashboard(notice: _notice)),
      );
      addTearDown(h.container.dispose);

      expect(await h.submit(), isA<Success<LateArrivalNoticeModel>>());
      expect(h.cachedNotice, _notice);
    });

    test(
      "a conflict caches the server's snapshot and keeps its message",
      () async {
        const conflict = ServerException(
          message: 'Anda sudah mengajukan Izin Datang Terlambat hari ini.',
          statusCode: 409,
        );
        final h = _Harness(
          submitResult: const Failure(conflict),
          cached: _dashboard(),
          serverDashboard: Success(_dashboard(notice: _notice)),
        );
        addTearDown(h.container.dispose);

        final result = await h.submit();

        expect(_message(result), conflict.message);
        expect(h.cachedNotice, _notice);
      },
    );

    test('an older backend without the endpoint says so', () async {
      final h = _Harness(
        submitResult: const Failure(
          ServerException(message: 'Not Found', statusCode: 404),
        ),
        cached: _dashboard(),
      );
      addTearDown(h.container.dispose);

      expect(_message(await h.submit()), lateArrivalUnavailableMessage);
    });

    test('validation errors pass through for the form', () async {
      const invalid = ValidationException(
        message: 'Alasan keterlambatan minimal 5 karakter.',
        errors: {
          'reason': ['Alasan keterlambatan minimal 5 karakter.'],
        },
      );
      final h = _Harness(
        submitResult: const Failure(invalid),
        cached: _dashboard(),
      );
      addTearDown(h.container.dispose);

      final result = await h.submit();

      expect((result as Failure).exception, invalid);
      expect(h.attendance.dashboardCalls, 0);
    });

    test('a double tap sends the notice once', () async {
      final gate = Completer<void>();
      final h = _Harness(
        submitResult: const Success(_notice),
        cached: _dashboard(),
        gate: gate,
      );
      addTearDown(h.container.dispose);

      final first = h.submit();
      final second = h.submit();
      gate.complete();

      final results = await Future.wait([first, second]);

      expect(h.lateArrival.submits, 1);
      expect(results, everyElement(isA<Success<LateArrivalNoticeModel>>()));
    });
  });
}
