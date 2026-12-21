import 'dart:async';

import 'package:aura_mobile/core/database/app_database.dart';
import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_store.dart';
import 'package:aura_mobile/features/attendance/data/local/dashboard_cache_store.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/data/sync/attendance_sync_service.dart';
import 'package:aura_mobile/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// In-memory [AttendanceQueueStore] keyed by client event id.
class _FakeQueueStore implements AttendanceQueueStore {
  final Map<String, AttendanceQueueEntry> entries = {};

  @override
  Future<void> save(AttendanceQueueEntry entry) async {
    entries[entry.clientEventId] = entry;
  }

  @override
  Future<bool> updateIfPresent(AttendanceQueueEntry entry) async {
    if (!entries.containsKey(entry.clientEventId)) return false;
    entries[entry.clientEventId] = entry;
    return true;
  }

  @override
  Future<void> replacePendingCheckOut(AttendanceQueueEntry entry) async {
    entries.removeWhere(
      (_, e) =>
          e.userId == entry.userId &&
          e.type == AttendanceEventType.checkOut &&
          e.status == QueuedEventStatus.pending &&
          e.capturedAt.substring(0, 10) == entry.capturedAt.substring(0, 10),
    );
    entries[entry.clientEventId] = entry;
  }

  @override
  Future<List<AttendanceQueueEntry>> pendingEntries(int userId) async {
    final pending =
        entries.values
            .where(
              (e) =>
                  e.userId == userId && e.status == QueuedEventStatus.pending,
            )
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return pending;
  }

  @override
  Future<List<AttendanceQueueEntry>> allEntries(int userId) async =>
      entries.values.where((e) => e.userId == userId).toList();

  @override
  Future<int> pendingCount(int userId) async => entries.values
      .where((e) => e.userId == userId && e.status == QueuedEventStatus.pending)
      .length;

  @override
  Future<void> purgeSyncedBefore(int userId, DateTime cutoff) async {
    entries.removeWhere(
      (_, e) =>
          e.userId == userId &&
          e.status == QueuedEventStatus.synced &&
          e.createdAt.isBefore(cutoff),
    );
  }

  @override
  Future<void> markRejectionsSeen(
    int userId,
    List<String> clientEventIds,
    DateTime seenAt,
  ) async {
    for (final id in clientEventIds) {
      final e = entries[id];
      if (e != null &&
          e.userId == userId &&
          e.status == QueuedEventStatus.rejected &&
          e.rejectionSeenAt == null) {
        entries[id] = e.copyWith(rejectionSeenAt: seenAt);
      }
    }
  }
}

/// A repository whose `syncEvent` returns a per-event scripted result (falling
/// back to [fallback]) and counts how many times it was called.
class _ScriptedRepository implements AttendanceRepository {
  _ScriptedRepository({
    this.byEventId = const {},
    ApiResult<AttendanceModel>? fallback,
  }) : fallback = fallback ?? Success(_ok);

  final Map<String, ApiResult<AttendanceModel>> byEventId;
  final ApiResult<AttendanceModel> fallback;

  final List<String> calls = [];

  @override
  Future<ApiResult<AttendanceModel>> syncEvent(
    AttendanceQueueEntry entry,
  ) async {
    calls.add(entry.clientEventId);
    return byEventId[entry.clientEventId] ?? fallback;
  }

  @override
  Future<ApiResult<AttendanceDashboardModel>> dashboard({String? month}) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<AttendanceHistoryModel>> history({
    int? page,
    int? perPage,
    String? month,
  }) => throw UnimplementedError();

  @override
  Future<ApiResult<List<AttendanceLocationModel>>> locations() =>
      throw UnimplementedError();
}

/// A repository whose [syncEvent] always fails as if offline, but parks the
/// [gatedEventId]'s sync on [gate] so a test can control the exact interleave
/// between two concurrent enqueues.
class _GatedOfflineRepository implements AttendanceRepository {
  _GatedOfflineRepository({required this.gatedEventId, required this.gate});

  final String gatedEventId;
  final Future<void> gate;

  @override
  Future<ApiResult<AttendanceModel>> syncEvent(
    AttendanceQueueEntry entry,
  ) async {
    if (entry.clientEventId == gatedEventId) await gate;
    return const Failure(NetworkException());
  }

  @override
  Future<ApiResult<AttendanceDashboardModel>> dashboard({String? month}) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<AttendanceHistoryModel>> history({
    int? page,
    int? perPage,
    String? month,
  }) => throw UnimplementedError();

  @override
  Future<ApiResult<List<AttendanceLocationModel>>> locations() =>
      throw UnimplementedError();
}

/// The server's ordering rule: a check-out is refused (422) until the owner's
/// check-in has been recorded. Each answer takes [latency]; the first
/// [failCheckIns] check-ins fail as if offline.
class _OrderingServer implements AttendanceRepository {
  _OrderingServer({this.latency = Duration.zero, this.failCheckIns = 0});

  final Duration latency;
  int failCheckIns;
  final _checkedIn = <int?>{};

  /// Every sync received, in arrival order.
  final sent = <String>[];

  /// Check-outs refused because their check-in was not recorded yet.
  final refused = <String>[];

  @override
  Future<ApiResult<AttendanceModel>> syncEvent(
    AttendanceQueueEntry entry,
  ) async {
    await Future<void>.delayed(latency);
    sent.add(entry.clientEventId);
    if (entry.type == AttendanceEventType.checkIn) {
      if (failCheckIns > 0) {
        failCheckIns--;
        return const Failure(NetworkException());
      }
      _checkedIn.add(entry.userId);
      return Success(_ok);
    }
    if (!_checkedIn.contains(entry.userId)) {
      refused.add(entry.clientEventId);
      return Failure(
        const ValidationException(
          message: 'Anda harus Check In terlebih dahulu sebelum Check Out.',
        ),
      );
    }
    return Success(_ok);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// In-memory [DashboardCacheStore] keyed by user id that counts writes and can
/// be made to fail, to observe the post-sync dashboard update.
class _FakeDashboardCache implements DashboardCacheStore {
  _FakeDashboardCache([Map<int, AttendanceDashboardModel> seed = const {}])
    : byUser = {...seed};

  final Map<int, AttendanceDashboardModel> byUser;
  int saves = 0;
  bool failReads = false;
  bool failSaves = false;

  @override
  Future<AttendanceDashboardModel?> read(int userId) async {
    if (failReads) throw StateError('cache read failed');
    return byUser[userId];
  }

  @override
  Future<void> save(int userId, AttendanceDashboardModel dashboard) async {
    if (failSaves) throw StateError('cache write failed');
    saves++;
    byUser[userId] = dashboard;
  }
}

const _ok = AttendanceModel(id: 1, status: 'present', statusLabel: 'Hadir');

const _userId = 7;

/// The day's record as the backend returns it after a sync.
AttendanceModel _record({String date = '2026-07-12', String? checkOutTime}) =>
    AttendanceModel(
      id: 41,
      attendanceDate: date,
      checkInTime: '08:00',
      checkOutTime: checkOutTime,
      status: 'present',
      statusLabel: 'Hadir',
      workMode: 'wfo',
      workModeLabel: 'WFO',
    );

/// A cached dashboard for [date] whose work hours and recap hold non-default
/// values, so a test can prove they survive the post-sync update.
AttendanceDashboardModel _cachedDashboard({
  String date = '2026-07-12',
  AttendanceModel? attendance,
}) => AttendanceDashboardModel(
  today: AttendanceTodayModel(
    date: date,
    isWorkingDay: true,
    workHours: const WorkHoursModel(start: '07:30', end: '16:30'),
    attendance: attendance,
  ),
  summary: const MonthlySummaryModel(
    month: '2026-07',
    hadir: 9,
    terlambat: 2,
    izin: 1,
    sakit: 1,
    dinas: 3,
    tidakAbsen: 4,
  ),
);

AttendanceQueueEntry _entry(
  String id, {
  int owner = _userId,
  DateTime? createdAt,
}) {
  return AttendanceQueueEntry(
    clientEventId: id,
    userId: owner,
    type: AttendanceEventType.checkIn,
    workMode: 'wfo',
    latitude: '3.5952000',
    longitude: '98.6722000',
    capturedAt: '2026-07-12T14:03:07+07:00',
    createdAt: createdAt ?? DateTime(2026, 7, 12, 14, 3, 7),
  );
}

AttendanceQueueEntry _checkOut(
  String id, {
  required String capturedAt,
  int owner = _userId,
}) {
  return AttendanceQueueEntry(
    clientEventId: id,
    userId: owner,
    type: AttendanceEventType.checkOut,
    latitude: '3.5952000',
    longitude: '98.6722000',
    capturedAt: capturedAt,
    createdAt: DateTime.parse(capturedAt),
  );
}

void main() {
  late _FakeQueueStore store;

  setUp(() => store = _FakeQueueStore());

  AttendanceSyncService serviceWith(
    _ScriptedRepository repository, {
    DateTime Function()? clock,
    DashboardCacheStore? dashboardCache,
  }) {
    return AttendanceSyncService(
      store,
      repository,
      clock: clock ?? () => DateTime(2026, 7, 12, 14, 5),
      dashboardCache: dashboardCache,
    );
  }

  group('enqueue', () {
    test('persists then marks the entry synced on success', () async {
      final service = serviceWith(_ScriptedRepository());

      final result = await service.enqueue(_entry('a'));

      expect(result.status, QueuedEventStatus.synced);
      expect(result.attempts, 1);
      expect(result.syncedAt, DateTime(2026, 7, 12, 14, 5));
      expect(store.entries['a']!.status, QueuedEventStatus.synced);
    });

    test('marks the entry rejected on a validation failure', () async {
      final service = serviceWith(
        _ScriptedRepository(
          byEventId: {
            'a': const Failure(
              ValidationException(message: 'Di luar radius kantor.'),
            ),
          },
        ),
      );

      final result = await service.enqueue(_entry('a'));

      expect(result.status, QueuedEventStatus.rejected);
      expect(result.lastError, 'Di luar radius kantor.');
    });

    test('keeps the entry pending on a network failure', () async {
      final service = serviceWith(
        _ScriptedRepository(
          byEventId: {'a': const Failure(NetworkException())},
        ),
      );

      final result = await service.enqueue(_entry('a'));

      expect(result.status, QueuedEventStatus.pending);
      expect(result.attempts, 1);
      expect(result.lastError, isNotNull);
    });

    test('keeps the entry pending on a 5xx server error', () async {
      final service = serviceWith(
        _ScriptedRepository(
          byEventId: {'a': const Failure(ServerException(statusCode: 503))},
        ),
      );

      final result = await service.enqueue(_entry('a'));

      expect(result.status, QueuedEventStatus.pending);
    });

    test('rejects on a non-auth 4xx server error', () async {
      final service = serviceWith(
        _ScriptedRepository(
          byEventId: {'a': const Failure(ServerException(statusCode: 409))},
        ),
      );

      final result = await service.enqueue(_entry('a'));

      expect(result.status, QueuedEventStatus.rejected);
    });

    test(
      'keeps the entry pending on a 401 so it retries after re-auth',
      () async {
        final service = serviceWith(
          _ScriptedRepository(
            byEventId: {'a': const Failure(UnauthorizedException())},
          ),
        );

        final result = await service.enqueue(_entry('a'));

        expect(result.status, QueuedEventStatus.pending);
      },
    );
  });

  group('flush', () {
    test('syncs all pending entries oldest first', () async {
      await store.save(_entry('old', createdAt: DateTime(2026, 7, 12, 8)));
      await store.save(_entry('new', createdAt: DateTime(2026, 7, 12, 10)));
      final repository = _ScriptedRepository();
      final service = serviceWith(repository);

      final summary = await service.flush(_userId);

      expect(repository.calls, ['old', 'new']);
      expect(summary.synced, 2);
      expect(summary.rejected, 0);
      expect(summary.stillPending, 0);
    });

    test('stops at the first transient failure', () async {
      await store.save(_entry('first', createdAt: DateTime(2026, 7, 12, 8)));
      await store.save(_entry('second', createdAt: DateTime(2026, 7, 12, 9)));
      await store.save(_entry('third', createdAt: DateTime(2026, 7, 12, 10)));
      final repository = _ScriptedRepository(
        byEventId: {'second': const Failure(NetworkException())},
      );
      final service = serviceWith(repository);

      final summary = await service.flush(_userId);

      // 'third' is never attempted.
      expect(repository.calls, ['first', 'second']);
      expect(summary.synced, 1);
      expect(summary.stillPending, 2);
      expect(store.entries['third']!.status, QueuedEventStatus.pending);
    });

    test('counts a terminal rejection and keeps going', () async {
      await store.save(_entry('bad', createdAt: DateTime(2026, 7, 12, 8)));
      await store.save(_entry('good', createdAt: DateTime(2026, 7, 12, 9)));
      final repository = _ScriptedRepository(
        byEventId: {
          'bad': const Failure(ValidationException(message: 'Ditolak.')),
        },
      );
      final service = serviceWith(repository);

      final summary = await service.flush(_userId);

      expect(repository.calls, ['bad', 'good']);
      expect(summary.synced, 1);
      expect(summary.rejected, 1);
      expect(summary.stillPending, 0);
    });

    test('does not re-send already synced or rejected entries', () async {
      await store.save(
        _entry('done').copyWith(status: QueuedEventStatus.synced),
      );
      await store.save(
        _entry('nope').copyWith(status: QueuedEventStatus.rejected),
      );
      final repository = _ScriptedRepository();
      final service = serviceWith(repository);

      final summary = await service.flush(_userId);

      expect(repository.calls, isEmpty);
      expect(summary.synced, 0);
    });

    test('only syncs the requested user\'s pending entries', () async {
      await store.save(_entry('a-in', createdAt: DateTime(2026, 7, 12, 8)));
      await store.save(
        _entry('b-in', owner: 8, createdAt: DateTime(2026, 7, 12, 9)),
      );
      final repository = _ScriptedRepository();
      final service = serviceWith(repository);

      final summary = await service.flush(_userId);

      // Account 8's entry is never sent under account 7's flush.
      expect(repository.calls, ['a-in']);
      expect(summary.synced, 1);
      expect(store.entries['b-in']!.status, QueuedEventStatus.pending);
    });
  });

  // Regression: a successful sync whose follow-up dashboard refresh fails must
  // not leave the pre-sync snapshot as the dashboard's offline fallback.
  group('dashboard cache after a successful sync', () {
    test(
      "replaces only today's attendance in the owner's same-day snapshot",
      () async {
        final cached = _cachedDashboard(attendance: _record());
        final cache = _FakeDashboardCache({_userId: cached});
        final returned = _record(checkOutTime: '17:00');
        final service = serviceWith(
          _ScriptedRepository(fallback: Success(returned)),
          dashboardCache: cache,
        );

        final result = await service.enqueue(
          _checkOut('co', capturedAt: '2026-07-12T17:00:00+07:00'),
        );

        expect(result.status, QueuedEventStatus.synced);
        // Date, working day, work hours and the monthly recap are kept.
        expect(
          cache.byUser[_userId],
          cached.copyWith(today: cached.today.copyWith(attendance: returned)),
        );
      },
    );

    test(
      "keeps today's Izin Datang Terlambat notice in the snapshot",
      () async {
        const notice = LateArrivalNoticeModel(
          id: 9,
          date: '2026-07-12',
          reason: 'Ban motor bocor di jalan.',
          submittedAt: '2026-07-12T07:40:00+07:00',
        );
        final cached = _cachedDashboard();
        final cache = _FakeDashboardCache({
          _userId: cached.copyWith(
            today: cached.today.copyWith(lateArrivalNotice: notice),
          ),
        });
        final service = serviceWith(
          _ScriptedRepository(fallback: Success(_record())),
          dashboardCache: cache,
        );

        await service.enqueue(_entry('ci'));

        final today = cache.byUser[_userId]!.today;
        expect(today.attendance, _record());
        // The offline lock source survives the post-sync update.
        expect(today.lateArrivalNotice, notice);
      },
    );

    test("stores the server's record, not the event's own capture", () async {
      // A delayed 17:00 check-out reaches a server that already holds 17:30:
      // last-write-wins keeps 17:30 and returns that row.
      final cache = _FakeDashboardCache({
        _userId: _cachedDashboard(attendance: _record()),
      });
      final service = serviceWith(
        _ScriptedRepository(fallback: Success(_record(checkOutTime: '17:30'))),
        dashboardCache: cache,
      );

      await service.enqueue(
        _checkOut('late', capturedAt: '2026-07-12T17:00:00+07:00'),
      );

      expect(cache.byUser[_userId]!.today.attendance?.checkOutTime, '17:30');
    });

    test('leaves a snapshot from another day untouched', () async {
      final yesterday = _cachedDashboard(
        date: '2026-07-11',
        attendance: _record(date: '2026-07-11', checkOutTime: '17:00'),
      );
      final cache = _FakeDashboardCache({_userId: yesterday});
      final service = serviceWith(
        _ScriptedRepository(fallback: Success(_record())),
        dashboardCache: cache,
      );

      await service.enqueue(_entry('ci'));

      expect(cache.saves, 0);
      expect(cache.byUser[_userId], yesterday);
    });

    test('never creates a snapshot when none is cached', () async {
      final cache = _FakeDashboardCache();
      final service = serviceWith(
        _ScriptedRepository(fallback: Success(_record())),
        dashboardCache: cache,
      );

      final result = await service.enqueue(_entry('ci'));

      expect(result.status, QueuedEventStatus.synced);
      expect(cache.saves, 0);
      expect(cache.byUser, isEmpty);
    });

    test('ignores a record without an attendance date', () async {
      final cached = _cachedDashboard();
      final cache = _FakeDashboardCache({_userId: cached});
      final service = serviceWith(
        _ScriptedRepository(fallback: const Success(_ok)),
        dashboardCache: cache,
      );

      await service.enqueue(_entry('ci'));

      expect(cache.saves, 0);
      expect(cache.byUser[_userId], cached);
    });

    test(
      'leaves the cache untouched when the sync is rejected or retried',
      () async {
        final cached = _cachedDashboard();
        final cache = _FakeDashboardCache({_userId: cached});
        final service = serviceWith(
          _ScriptedRepository(
            byEventId: {
              'bad': const Failure(ValidationException(message: 'Ditolak.')),
              'later': const Failure(RequestTimeoutException()),
            },
          ),
          dashboardCache: cache,
        );

        final rejected = await service.enqueue(_entry('bad'));
        final pending = await service.enqueue(_entry('later'));

        expect(rejected.status, QueuedEventStatus.rejected);
        expect(pending.status, QueuedEventStatus.pending);
        expect(cache.saves, 0);
        expect(cache.byUser[_userId], cached);
      },
    );

    test("only updates the event owner's snapshot", () async {
      final mine = _cachedDashboard();
      final theirs = _cachedDashboard();
      final cache = _FakeDashboardCache({_userId: mine, 8: theirs});
      final returned = _record();
      final service = serviceWith(
        _ScriptedRepository(fallback: Success(returned)),
        dashboardCache: cache,
      );

      await service.enqueue(_entry('b-in', owner: 8));

      expect(cache.byUser[8]!.today.attendance, returned);
      expect(cache.byUser[_userId], mine);
    });

    test('skips an entry without an owner', () async {
      final cache = _FakeDashboardCache({_userId: _cachedDashboard()});
      final service = serviceWith(
        _ScriptedRepository(fallback: Success(_record())),
        dashboardCache: cache,
      );

      final result = await service.enqueue(
        _entry('legacy').copyWith(userId: null),
      );

      expect(result.status, QueuedEventStatus.synced);
      expect(cache.saves, 0);
    });

    test('a failing cache read never changes the flush outcome', () async {
      await store.save(_entry('first', createdAt: DateTime(2026, 7, 12, 8)));
      await store.save(_entry('second', createdAt: DateTime(2026, 7, 12, 9)));
      final repository = _ScriptedRepository(fallback: Success(_record()));
      final service = serviceWith(
        repository,
        dashboardCache: _FakeDashboardCache({_userId: _cachedDashboard()})
          ..failReads = true,
      );

      final summary = await service.flush(_userId);

      expect(repository.calls, ['first', 'second']);
      expect(summary.synced, 2);
      expect(summary.stillPending, 0);
      expect(store.entries['first']!.status, QueuedEventStatus.synced);
      expect(store.entries['second']!.status, QueuedEventStatus.synced);
    });

    test('a failing cache write never changes the sync outcome', () async {
      final service = serviceWith(
        _ScriptedRepository(fallback: Success(_record())),
        dashboardCache: _FakeDashboardCache({_userId: _cachedDashboard()})
          ..failSaves = true,
      );

      final result = await service.enqueue(_entry('ci'));

      expect(result.status, QueuedEventStatus.synced);
      expect(store.entries['ci']!.status, QueuedEventStatus.synced);
    });

    test('flush leaves the newest server record in the cache', () async {
      await store.save(
        _entry('ci', createdAt: DateTime.parse('2026-07-12T08:00:00+07:00')),
      );
      await store.save(
        _checkOut('co', capturedAt: '2026-07-12T17:00:00+07:00'),
      );
      final checkedOut = _record(checkOutTime: '17:00');
      final cache = _FakeDashboardCache({_userId: _cachedDashboard()});
      final service = serviceWith(
        _ScriptedRepository(
          byEventId: {'ci': Success(_record()), 'co': Success(checkedOut)},
        ),
        dashboardCache: cache,
      );

      final summary = await service.flush(_userId);

      expect(summary.synced, 2);
      expect(cache.saves, 2);
      expect(cache.byUser[_userId]!.today.attendance, checkedOut);
    });
  });

  group('enqueue keeps the capture order', () {
    /// This morning's check-in, captured but not sent yet.
    AttendanceQueueEntry morningCheckIn({
      String id = 'in',
      int owner = _userId,
    }) => _entry(id, owner: owner, createdAt: DateTime(2026, 7, 12, 7, 55));

    AttendanceQueueEntry eveningCheckOut({String id = 'out'}) =>
        _checkOut(id, capturedAt: '2026-07-12T17:05:00+07:00');

    test('a check-out waits for an older pending check-in, which is sent '
        'first', () async {
      await store.save(morningCheckIn());
      final server = _OrderingServer();
      final service = AttendanceSyncService(store, server);

      final result = await service.enqueue(eveningCheckOut());

      expect(server.sent, ['in', 'out']);
      expect(server.refused, isEmpty);
      expect(result.status, QueuedEventStatus.synced);
      expect(store.entries['in']!.status, QueuedEventStatus.synced);
      expect(store.entries['out']!.status, QueuedEventStatus.synced);
    });

    test('while the older check-in still fails, the check-out stays pending '
        'and is not sent', () async {
      await store.save(morningCheckIn());
      final server = _OrderingServer(failCheckIns: 1);
      final service = AttendanceSyncService(store, server);

      final result = await service.enqueue(eveningCheckOut());

      expect(server.sent, ['in']);
      expect(server.refused, isEmpty);
      expect(result.status, QueuedEventStatus.pending);
      expect(store.entries['out']!.status, QueuedEventStatus.pending);

      // The next flush sends both, in order.
      await service.flush(_userId);
      expect(server.sent, ['in', 'in', 'out']);
      expect(server.refused, isEmpty);
      expect(store.entries['out']!.status, QueuedEventStatus.synced);
    });

    test('with nothing older pending, only the new capture is sent, as '
        'before', () async {
      final server = _OrderingServer();
      final service = AttendanceSyncService(store, server);

      final result = await service.enqueue(morningCheckIn());

      expect(server.sent, ['in']);
      expect(result.status, QueuedEventStatus.synced);
      expect(result.attempts, 1);
    });

    test("another user's pending capture does not hold it back", () async {
      await store.save(morningCheckIn(id: 'other-in', owner: 8));
      final server = _OrderingServer();
      final service = AttendanceSyncService(store, server);

      await service.enqueue(morningCheckIn());

      expect(server.sent, ['in']);
      expect(store.entries['other-in']!.status, QueuedEventStatus.pending);
    });

    test('an older capture already rejected does not hold it back', () async {
      await store.save(
        morningCheckIn(id: 'old').copyWith(status: QueuedEventStatus.rejected),
      );
      final server = _OrderingServer();
      final service = AttendanceSyncService(store, server);

      await service.enqueue(morningCheckIn());

      expect(server.sent, ['in']);
      expect(store.entries['old']!.status, QueuedEventStatus.rejected);
    });

    for (final failCheckIns in [0, 1]) {
      test('triggers running at once never send a check-out before its '
          'check-in ($failCheckIns check-in failure)', () async {
        await store.save(morningCheckIn());
        final server = _OrderingServer(
          latency: const Duration(milliseconds: 5),
          failCheckIns: failCheckIns,
        );
        final service = AttendanceSyncService(store, server);

        // Session start, reconnect and the Presensi page all flushing while
        // the check-out is captured.
        await Future.wait([
          service.flush(_userId),
          service.enqueue(eveningCheckOut()),
          service.flush(_userId),
          service.flush(_userId),
        ]);
        await service.flush(_userId);

        expect(server.refused, isEmpty);
        expect(
          store.entries.values.map((e) => e.status),
          everyElement(QueuedEventStatus.synced),
        );
      });
    }
  });

  // Regression: two near-simultaneous same-day offline check-out captures must
  // never leave more than one pending row. Uses the real sqflite store so the
  // atomicity of replacePendingCheckOut is exercised end to end.
  group('enqueue check-out compaction under concurrency', () {
    late Database db;
    late SqfliteAttendanceQueueStore realStore;

    setUpAll(sqfliteFfiInit);

    setUp(() async {
      db = await openAppDatabase(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      realStore = SqfliteAttendanceQueueStore(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('two simultaneous same-day offline check-outs leave exactly one '
        'pending, holding the latest captured_at', () async {
      // 'co-A' parks inside syncEvent until the gate opens; 'co-B' fails
      // (offline) immediately. This forces the exact interleave that used to
      // resurrect a compacted-away check-out:
      //   compaction(A) inserts A -> compaction(B) deletes A, inserts B
      //   -> B fails offline and stays pending
      //   -> A's gated offline sync finally fails and tries to persist.
      final gate = Completer<void>();
      final repository = _GatedOfflineRepository(
        gatedEventId: 'co-A',
        gate: gate.future,
      );
      final service = AttendanceSyncService(
        realStore,
        repository,
        clock: () => DateTime(2026, 7, 12, 14, 5),
      );

      // co-B is captured a few seconds after co-A, so it holds the latest
      // captured_at and must be the survivor.
      final fA = service.enqueue(
        _checkOut('co-A', capturedAt: '2026-07-12T15:00:00+07:00'),
      );
      final fB = service.enqueue(
        _checkOut('co-B', capturedAt: '2026-07-12T15:00:05+07:00'),
      );

      // B settles fully first: the queue now holds only the newest capture.
      await fB;

      // Releasing A lets its offline sync fail; the old insert-or-replace
      // persistence would resurrect co-A here, yielding two pending rows.
      gate.complete();
      await fA;

      final pending = await realStore.pendingEntries(_userId);
      expect(pending, hasLength(1));
      expect(pending.single.clientEventId, 'co-B');
      expect(pending.single.type, AttendanceEventType.checkOut);
      expect(pending.single.capturedAt, '2026-07-12T15:00:05+07:00');
      expect(await realStore.pendingCount(_userId), 1);
    });
  });
}
