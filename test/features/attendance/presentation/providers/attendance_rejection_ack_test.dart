import 'dart:async';

import 'package:aura_mobile/core/network/connectivity_providers.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_store.dart';
import 'package:aura_mobile/features/attendance/data/local/offline_providers.dart';
import 'package:aura_mobile/features/attendance/data/sync/attendance_sync_service.dart';
import 'package:aura_mobile/features/attendance/data/sync/sync_providers.dart';
import 'package:aura_mobile/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_queue_controller.dart';
import 'package:aura_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../post_sync_refresh_test_support.dart';

// The read mark of a rejected capture's notice: which rejections are still
// unread, and how "Mengerti" marks them read for good.

AttendanceQueueEntry _capture(
  String id, {
  required String capturedAt,
  QueuedEventStatus status = QueuedEventStatus.rejected,
  int owner = 7,
  DateTime? seenAt,
}) => AttendanceQueueEntry(
  clientEventId: id,
  userId: owner,
  type: AttendanceEventType.checkIn,
  workMode: 'wfo',
  capturedAt: capturedAt,
  status: status,
  attempts: 1,
  lastError: status == QueuedEventStatus.rejected ? 'Ditolak ($id).' : null,
  createdAt: DateTime.parse(capturedAt.substring(0, 19)),
  rejectionSeenAt: seenAt,
);

/// A queue whose read-mark writes wait for [gate], or fail with [failWith].
class _Queue extends MemoryAttendanceQueueStore {
  Completer<void>? gate;
  Object? failWith;
  int markWrites = 0;

  @override
  Future<void> markRejectionsSeen(
    int userId,
    List<String> clientEventIds,
    DateTime seenAt,
  ) async {
    markWrites++;
    await gate?.future;
    if (failWith case final error?) throw error;
    return super.markRejectionsSeen(userId, clientEventIds, seenAt);
  }
}

/// A sync engine with nothing to send: its flush only makes the controller
/// reload the queue from the store.
class _IdleSync extends AttendanceSyncService {
  _IdleSync(AttendanceQueueStore store) : super(store, _NoRepository());

  @override
  Future<SyncSummary> flush(int userId) async =>
      const SyncSummary(synced: 0, rejected: 0, stillPending: 0);
}

class _NoRepository implements AttendanceRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

ProviderContainer _container(_Queue queue, {int userId = 7}) =>
    ProviderContainer.test(
      overrides: [
        currentUserIdProvider.overrideWithValue(userId),
        attendanceQueueStoreProvider.overrideWith((ref) async => queue),
        attendanceSyncServiceProvider.overrideWith(
          (ref) async => _IdleSync(queue),
        ),
        connectivityChangesProvider.overrideWith((ref) => const Stream.empty()),
      ],
    );

List<String> _unseenIds(ProviderContainer container) => [
  for (final e in container.read(unseenRejectedAttendancesProvider))
    e.clientEventId,
];

void main() {
  test('lists only unread rejections of the signed-in user, oldest capture '
      'first', () async {
    final queue = _Queue();
    for (final entry in [
      _capture('late', capturedAt: '2026-12-17T19:21:05+07:00'),
      _capture('early', capturedAt: '2026-12-16T18:00:00+07:00'),
      _capture(
        'read',
        capturedAt: '2026-12-15T18:00:00+07:00',
        seenAt: DateTime(2026, 12, 15, 19),
      ),
      _capture(
        'pending',
        capturedAt: '2026-12-17T07:00:00+07:00',
        status: QueuedEventStatus.pending,
      ),
      _capture(
        'synced',
        capturedAt: '2026-12-17T07:30:00+07:00',
        status: QueuedEventStatus.synced,
      ),
      _capture('other', capturedAt: '2026-12-17T08:00:00+07:00', owner: 8),
    ]) {
      await queue.save(entry);
    }
    final container = _container(queue);
    await container.read(attendanceQueueControllerProvider.future);

    expect(_unseenIds(container), ['early', 'late']);
  });

  test('"Mengerti" marks the notice read at once, then stores it', () async {
    final queue = _Queue()..gate = Completer<void>();
    await queue.save(_capture('r', capturedAt: '2026-12-17T19:21:05+07:00'));
    final container = _container(queue);
    await container.read(attendanceQueueControllerProvider.future);
    expect(_unseenIds(container), ['r']);

    final done = container
        .read(attendanceQueueControllerProvider.notifier)
        .acknowledgeRejections(['r']);

    // Read before anything is stored: the dialog closing on this tap finds
    // nothing left to show.
    expect(_unseenIds(container), isEmpty);
    expect((await queue.allEntries(7)).single.rejectionSeenAt, isNull);

    queue.gate!.complete();
    await done;
    final stored = (await queue.allEntries(7)).single;
    expect(stored.rejectionSeenAt, isNotNull);
    // The rejection itself is kept.
    expect(stored.status, QueuedEventStatus.rejected);
    expect(stored.lastError, 'Ditolak (r).');
    expect(queue.markWrites, 1);
  });

  test('a reload that read the queue before the mark was stored does not '
      'bring the notice back', () async {
    final queue = _Queue()..gate = Completer<void>();
    await queue.save(_capture('r', capturedAt: '2026-12-17T19:21:05+07:00'));
    final container = _container(queue);
    final controller = container.read(
      attendanceQueueControllerProvider.notifier,
    );
    await container.read(attendanceQueueControllerProvider.future);

    final done = controller.acknowledgeRejections(['r']);
    // A sync finishing meanwhile reloads the queue, still unread in store.
    await controller.flush();
    expect(_unseenIds(container), isEmpty);

    queue.gate!.complete();
    await done;
    await controller.flush();
    expect(_unseenIds(container), isEmpty);
  });

  test('when the mark cannot be stored, the notice comes back rather than '
      'being lost', () async {
    final queue = _Queue()..failWith = StateError('disk full');
    await queue.save(_capture('r', capturedAt: '2026-12-17T19:21:05+07:00'));
    final container = _container(queue);
    await container.read(attendanceQueueControllerProvider.future);

    await container
        .read(attendanceQueueControllerProvider.notifier)
        .acknowledgeRejections(['r']);

    expect(_unseenIds(container), ['r']);
    expect((await queue.allEntries(7)).single.rejectionSeenAt, isNull);
  });

  test('a rejection that arrives later is unread, the read one stays read, '
      'also after a restart', () async {
    final queue = _Queue();
    await queue.save(
      _capture('first', capturedAt: '2026-12-17T19:21:05+07:00'),
    );
    var container = _container(queue);
    await container.read(attendanceQueueControllerProvider.future);
    await container
        .read(attendanceQueueControllerProvider.notifier)
        .acknowledgeRejections(['first']);
    container.dispose();

    await queue.save(
      _capture('second', capturedAt: '2026-12-17T19:40:12+07:00'),
    );
    // A new start of the app: nothing in memory, only the stored queue.
    container = _container(queue);
    await container.read(attendanceQueueControllerProvider.future);

    expect(_unseenIds(container), ['second']);
  });

  test('another account never sees, nor marks, these rejections', () async {
    final queue = _Queue();
    await queue.save(_capture('mine', capturedAt: '2026-12-17T19:21:05+07:00'));
    final container = _container(queue, userId: 8);
    await container.read(attendanceQueueControllerProvider.future);

    expect(_unseenIds(container), isEmpty);
    await container
        .read(attendanceQueueControllerProvider.notifier)
        .acknowledgeRejections(['mine']);
    expect((await queue.allEntries(7)).single.rejectionSeenAt, isNull);
  });
}
