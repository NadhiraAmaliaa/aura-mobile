import 'dart:async';
import 'dart:io';

import 'package:aura_mobile/app/session_sync.dart';
import 'package:aura_mobile/core/database/app_database.dart';
import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/core/network/connectivity_providers.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_store.dart';
import 'package:aura_mobile/features/attendance/data/local/dashboard_cache_store.dart';
import 'package:aura_mobile/features/attendance/data/local/offline_providers.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/data/sync/attendance_sync_service.dart';
import 'package:aura_mobile/features/attendance/data/sync/sync_providers.dart';
import 'package:aura_mobile/features/attendance/data/attendance_providers.dart';
import 'package:aura_mobile/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:aura_mobile/features/auth/data/auth_providers.dart';
import 'package:aura_mobile/features/auth/data/models/auth_models.dart';
import 'package:aura_mobile/features/auth/data/models/user_model.dart';
import 'package:aura_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_notifier.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A minimal authenticated auth repository. Only [currentToken] and [me] are
/// exercised by the session bootstrap.
class _AuthedRepository implements AuthRepository {
  const _AuthedRepository(this.user);

  final UserModel user;

  @override
  Future<String?> currentToken() async => 'valid-token';

  @override
  Future<ApiResult<UserModel>> me() async => Success(user);

  @override
  Future<UserModel?> cachedUser() async => user;

  @override
  Future<ApiResult<void>> logout() async => const Success<void>(null);

  @override
  Future<ApiResult<UserModel>> login(LoginRequest request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<UserModel>> updateContact(ContactUpdateRequest request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<void>> updatePassword(PasswordUpdateRequest request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<UserModel>> updateAvatar(File photo) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<UserModel>> deleteAvatar() => throw UnimplementedError();
}

/// An unauthenticated auth repository (no token) — the session stays on login.
class _AnonymousRepository implements AuthRepository {
  const _AnonymousRepository();

  @override
  Future<String?> currentToken() async => null;

  @override
  Future<ApiResult<UserModel>> me() => throw UnimplementedError();

  @override
  Future<UserModel?> cachedUser() async => null;

  @override
  Future<ApiResult<void>> logout() async => const Success<void>(null);

  @override
  Future<ApiResult<UserModel>> login(LoginRequest request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<UserModel>> updateContact(ContactUpdateRequest request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<void>> updatePassword(PasswordUpdateRequest request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<UserModel>> updateAvatar(File photo) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<UserModel>> deleteAvatar() => throw UnimplementedError();
}

/// A sync service that only counts [flush] calls; the queue plumbing beneath is
/// never touched (the base ctor gets throwing dummies it will not call).
class _CountingSyncService extends AttendanceSyncService {
  _CountingSyncService() : super(_DummyStore(), _DummyRepository());

  int flushes = 0;

  @override
  Future<SyncSummary> flush(int userId) async {
    flushes++;
    return const SyncSummary(synced: 0, rejected: 0, stillPending: 0);
  }
}

class _DummyStore implements AttendanceQueueStore {
  @override
  Future<List<AttendanceQueueEntry>> allEntries(int userId) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _DummyRepository implements AttendanceRepository {
  const _DummyRepository();

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

const _user = UserModel(id: 7, name: 'Intern Satu', role: 'intern');
const _otherUser = UserModel(id: 8, name: 'Intern Dua', role: 'intern');

/// The real SQLite queue, counting how often each user's pending entries are
/// read: once per flush.
class _CountingQueue implements AttendanceQueueStore {
  _CountingQueue(this._inner);

  final AttendanceQueueStore _inner;
  final flushReads = <int, int>{};

  int flushesOf(int userId) => flushReads[userId] ?? 0;

  @override
  Future<List<AttendanceQueueEntry>> pendingEntries(int userId) {
    flushReads[userId] = flushesOf(userId) + 1;
    return _inner.pendingEntries(userId);
  }

  @override
  Future<void> save(AttendanceQueueEntry entry) => _inner.save(entry);

  @override
  Future<bool> updateIfPresent(AttendanceQueueEntry entry) =>
      _inner.updateIfPresent(entry);

  @override
  Future<void> replacePendingCheckOut(AttendanceQueueEntry entry) =>
      _inner.replacePendingCheckOut(entry);

  @override
  Future<List<AttendanceQueueEntry>> allEntries(int userId) =>
      _inner.allEntries(userId);

  @override
  Future<int> pendingCount(int userId) => _inner.pendingCount(userId);

  @override
  Future<void> purgeSyncedBefore(int userId, DateTime cutoff) =>
      _inner.purgeSyncedBefore(userId, cutoff);

  @override
  Future<void> markRejectionsSeen(
    int userId,
    List<String> clientEventIds,
    DateTime seenAt,
  ) => _inner.markRejectionsSeen(userId, clientEventIds, seenAt);
}

/// The sync endpoint: answers every capture with [result], recording each.
class _Backend implements AttendanceRepository {
  ApiResult<AttendanceModel> result = const Failure(NetworkException());
  final sent = <String>[];

  @override
  Future<ApiResult<AttendanceModel>> syncEvent(
    AttendanceQueueEntry entry,
  ) async {
    sent.add(entry.clientEventId);
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _NoDashboardCache implements DashboardCacheStore {
  @override
  Future<AttendanceDashboardModel?> read(int userId) async => null;

  @override
  Future<void> save(int userId, AttendanceDashboardModel dashboard) async {}
}

const _accepted = Success(
  AttendanceModel(id: 1, status: 'present', statusLabel: 'Hadir'),
);

AttendanceQueueEntry _capture(String id, {int owner = 7}) =>
    AttendanceQueueEntry(
      clientEventId: id,
      userId: owner,
      type: AttendanceEventType.checkIn,
      workMode: 'wfo',
      capturedAt: '2026-07-22T07:55:00+07:00',
      createdAt: DateTime(2026, 7, 22, 7, 55),
    );

/// Long enough for a runaway re-flush to show up hundreds of times.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 300));

void main() {
  // The queue controller subscribes to connectivity changes on build; the
  // binding must exist even though that stream is overridden below.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('sessionQueueSync', () {
    test('flushes the queue once the session is authenticated', () async {
      final syncService = _CountingSyncService();
      final container = ProviderContainer.test(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            const _AuthedRepository(_user),
          ),
          attendanceSyncServiceProvider.overrideWith(
            (ref) async => syncService,
          ),
          attendanceQueueStoreProvider.overrideWith(
            (ref) async => _DummyStore(),
          ),
          connectivityChangesProvider.overrideWith(
            (ref) => const Stream.empty(),
          ),
        ],
      );
      final sub = container.listen(sessionQueueSyncProvider, (_, _) {});
      addTearDown(sub.close);

      // Let the auth bootstrap resolve to authenticated, then let the
      // fire-and-forget flush run.
      await container.read(authProvider.future);
      await pumpEventQueue();

      expect(syncService.flushes, greaterThanOrEqualTo(1));
    });

    test('never touches the queue while unauthenticated', () async {
      final syncService = _CountingSyncService();
      final container = ProviderContainer.test(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            const _AnonymousRepository(),
          ),
          attendanceSyncServiceProvider.overrideWith(
            (ref) async => syncService,
          ),
          attendanceQueueStoreProvider.overrideWith(
            (ref) async => _DummyStore(),
          ),
          connectivityChangesProvider.overrideWith(
            (ref) => const Stream.empty(),
          ),
        ],
      );
      final sub = container.listen(sessionQueueSyncProvider, (_, _) {});
      addTearDown(sub.close);

      await container.read(authProvider.future);
      await pumpEventQueue();

      expect(syncService.flushes, isZero);
    });
  });

  group('what triggers a sync (real queue)', () {
    late Database db;
    late _CountingQueue queue;
    late _Backend backend;
    late StreamController<List<ConnectivityResult>> network;
    late ProviderContainer container;

    setUpAll(sqfliteFfiInit);

    setUp(() async {
      db = await openAppDatabase(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      queue = _CountingQueue(SqfliteAttendanceQueueStore(db));
      backend = _Backend();
      network = StreamController<List<ConnectivityResult>>.broadcast();
      container = ProviderContainer.test(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            const _AuthedRepository(_user),
          ),
          attendanceRepositoryProvider.overrideWithValue(backend),
          attendanceQueueStoreProvider.overrideWith((ref) async => queue),
          dashboardCacheStoreProvider.overrideWith(
            (ref) async => _NoDashboardCache(),
          ),
          connectivityChangesProvider.overrideWith((ref) => network.stream),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await network.close();
      await db.close();
    });

    /// Signs in as [_user], as the app does on start, and lets it settle.
    Future<void> start() async {
      container.listen(sessionQueueSyncProvider, (_, _) {});
      await container.read(authProvider.future);
      await _settle();
    }

    Future<QueuedEventStatus> statusOf(String id, {int owner = 7}) async =>
        (await queue.allEntries(
          owner,
        )).singleWhere((entry) => entry.clientEventId == id).status;

    test(
      'an empty queue is read once per session start, not over and over',
      () async {
        await start();

        expect(queue.flushesOf(_user.id), 1);
        expect(backend.sent, isEmpty);
      },
    );

    test('a capture that keeps failing is tried once, not in a loop', () async {
      await queue.save(_capture('a'));

      await start();

      expect(backend.sent, ['a']);
      expect(queue.flushesOf(_user.id), 1);
      expect(await statusOf('a'), QueuedEventStatus.pending);
    });

    test('connectivity coming back sends the pending capture, once', () async {
      await queue.save(_capture('a'));
      await start();
      expect(backend.sent, ['a']);

      backend.result = _accepted;
      network.add([ConnectivityResult.none]);
      await _settle();
      expect(backend.sent, ['a'], reason: 'still offline');

      network.add([ConnectivityResult.wifi]);
      await _settle();

      expect(backend.sent, ['a', 'a']);
      expect(await statusOf('a'), QueuedEventStatus.synced);
      expect(queue.flushesOf(_user.id), 2);
    });

    test(
      'a new sign-in flushes once; another user only their own queue',
      () async {
        await queue.save(_capture('mine'));
        await queue.save(_capture('theirs', owner: _otherUser.id));
        await start();
        expect(backend.sent, ['mine']);

        // Another intern signs in on this phone.
        backend.result = _accepted;
        container.read(authProvider.notifier).onAuthenticated(_otherUser);
        await _settle();

        expect(backend.sent, ['mine', 'theirs']);
        expect(queue.flushesOf(_otherUser.id), 1);
        expect(await statusOf('mine'), QueuedEventStatus.pending);

        // The first intern signs in again: their capture is sent then.
        container.read(authProvider.notifier).onAuthenticated(_user);
        await _settle();

        expect(backend.sent, ['mine', 'theirs', 'mine']);
        expect(await statusOf('mine'), QueuedEventStatus.synced);
        expect(queue.flushesOf(_user.id), 2);
      },
    );

    test('signed out, nothing is flushed, not even on reconnect', () async {
      await queue.save(_capture('a'));
      await start();
      final readsBefore = Map.of(queue.flushReads);

      await container.read(authProvider.notifier).logout();
      network.add([ConnectivityResult.none]);
      network.add([ConnectivityResult.mobile]);
      await _settle();

      expect(queue.flushReads, readsBefore);
      expect(backend.sent, ['a']);
      expect(await statusOf('a'), QueuedEventStatus.pending);
    });
  });
}
