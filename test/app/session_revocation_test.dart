import 'dart:async';

import 'package:aura_mobile/app/session_sync.dart';
import 'package:aura_mobile/core/database/app_database.dart';
import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/core/network/connectivity_providers.dart';
import 'package:aura_mobile/core/providers/core_providers.dart';
import 'package:aura_mobile/features/attendance/data/attendance_providers.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_store.dart';
import 'package:aura_mobile/features/attendance/data/local/offline_providers.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/auth/data/auth_providers.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_notifier.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_state.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'startup_test_support.dart';

// The offline attendance queue across a session the server rejects: the real
// session-driven flush, queue controller, sync service and SQLite queue, with
// only the backend faked. The backend answers a sync with a 401 and reports
// the rejected session as the auth interceptor does.

/// The sync endpoint: answers with [result] and, for a 401, reports the
/// rejected session like the auth interceptor.
class _SyncBackend extends FakeAttendanceRepository {
  _SyncBackend(this.onRevoked);

  final void Function() onRevoked;
  ApiResult<AttendanceModel> result = Failure(const UnauthorizedException());
  int rejectedAttempts = 0;
  final synced = <String>[];

  @override
  Future<ApiResult<AttendanceModel>> syncEvent(
    AttendanceQueueEntry entry,
  ) async {
    if (result is Failure) {
      rejectedAttempts++;
      onRevoked();
    } else {
      synced.add(entry.clientEventId);
    }
    return result;
  }
}

AttendanceQueueEntry _capture(String id, AttendanceEventType type) =>
    AttendanceQueueEntry(
      clientEventId: id,
      userId: startupUser.id,
      type: type,
      workMode: type == AttendanceEventType.checkIn ? 'wfo' : null,
      latitude: '-6.2000000',
      longitude: '106.8000000',
      capturedAt: '2026-07-22T07:55:00+07:00',
      officeId: 1,
      officeName: 'Kantor Pusat',
      officeLatitude: '-6.2000000',
      officeLongitude: '106.8000000',
      officeRadius: 100,
      createdAt: DateTime(2026, 7, 22, 7, 55),
    );

/// Waits, up to two seconds, until [done] holds, then a little longer so
/// anything it set off has run too.
Future<void> _until(FutureOr<bool> Function() done) async {
  for (var i = 0; i < 200 && !await done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  await Future<void>.delayed(const Duration(milliseconds: 50));
}

void main() {
  late Database db;
  late SqfliteAttendanceQueueStore queue;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    db = await openAppDatabase(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    queue = SqfliteAttendanceQueueStore(db);
    // Captured offline earlier: a check-in and a check-out, both unsent.
    await queue.save(_capture('in', AttendanceEventType.checkIn));
    await queue.save(_capture('out', AttendanceEventType.checkOut));
  });

  tearDown(() => db.close());

  test('a rejected session keeps every unsent capture, and the next sign-in '
      'sends them', () async {
    late ProviderContainer container;
    final backend = _SyncBackend(
      () => container.read(sessionRevocationProvider.notifier).revoked(),
    );
    final auth = FakeAuthRepository(token: 'valid-token');
    container = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        attendanceRepositoryProvider.overrideWithValue(backend),
        attendanceQueueStoreProvider.overrideWith((ref) async => queue),
        dashboardCacheStoreProvider.overrideWith(
          (ref) async => FakeDashboardCache(),
        ),
        connectivityChangesProvider.overrideWith(
          (ref) => const Stream<List<ConnectivityResult>>.empty(),
        ),
      ],
    );
    // As AuraApp does: the session drives the queue.
    container.listen(sessionQueueSyncProvider, (_, _) {});

    // Signed in; the session's flush meets the rejected session.
    expect(await container.read(authProvider.future), isA<Authenticated>());
    await _until(() => backend.rejectedAttempts > 0);

    expect(container.read(authProvider).value, isA<Unauthenticated>());
    expect(container.read(sessionExpiredNoticeProvider), isTrue);
    // Nothing was dropped or marked: both captures still wait to be sent.
    final kept = await queue.allEntries(startupUser.id);
    expect(
      kept.map((entry) => entry.clientEventId),
      unorderedEquals(['in', 'out']),
    );
    expect(
      kept.map((entry) => entry.status),
      everyElement(QueuedEventStatus.pending),
    );
    expect(await queue.pendingCount(startupUser.id), 2);
    // Signed out at the first rejection: no further attempts with it.
    expect(backend.rejectedAttempts, 1);

    // Signing in again sends them. (The session may start a second flush;
    // the server treats a capture it already has as a replay.)
    backend.result = const Success(
      AttendanceModel(id: 1, status: 'present', statusLabel: 'Hadir'),
    );
    container.read(authProvider.notifier).onAuthenticated(startupUser);
    await _until(() async => await queue.pendingCount(startupUser.id) == 0);

    expect(backend.synced.first, 'in');
    expect(backend.synced.toSet(), {'in', 'out'});
    expect(await queue.pendingCount(startupUser.id), 0);
    expect(container.read(authProvider).value, isA<Authenticated>());
  });
}
