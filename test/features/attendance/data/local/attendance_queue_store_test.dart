import 'dart:io';

import 'package:aura_mobile/core/database/app_database.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;
  late SqfliteAttendanceQueueStore store;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    db = await openAppDatabase(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    store = SqfliteAttendanceQueueStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  const userId = 7;

  AttendanceQueueEntry entry(
    String id, {
    int owner = userId,
    AttendanceEventType type = AttendanceEventType.checkIn,
    QueuedEventStatus status = QueuedEventStatus.pending,
    DateTime? createdAt,
    bool? autoTime,
    String capturedAt = '2026-07-12T14:03:07+07:00',
  }) {
    return AttendanceQueueEntry(
      clientEventId: id,
      userId: owner,
      type: type,
      workMode: type == AttendanceEventType.checkIn ? 'wfo' : null,
      latitude: '3.5952000',
      longitude: '98.6722000',
      capturedAt: capturedAt,
      officeId: 5,
      officeName: 'Kantor Pusat',
      officeLatitude: '3.5952000',
      officeLongitude: '98.6722000',
      officeRadius: 200,
      autoTimeEnabled: autoTime,
      status: status,
      createdAt: createdAt ?? DateTime(2026, 7, 12, 14, 3, 7),
    );
  }

  test('saves and reads back an entry with all fields intact', () async {
    await store.save(entry('a', autoTime: true));

    final all = await store.allEntries(userId);

    expect(all, hasLength(1));
    final saved = all.single;
    expect(saved.clientEventId, 'a');
    expect(saved.type, AttendanceEventType.checkIn);
    expect(saved.workMode, 'wfo');
    expect(saved.latitude, '3.5952000');
    expect(saved.capturedAt, '2026-07-12T14:03:07+07:00');
    expect(saved.officeId, 5);
    expect(saved.officeName, 'Kantor Pusat');
    expect(saved.officeRadius, 200);
    expect(saved.autoTimeEnabled, isTrue);
    expect(saved.status, QueuedEventStatus.pending);
    expect(saved.attempts, 0);
  });

  test('preserves a null auto-time flag', () async {
    await store.save(entry('a'));

    final saved = (await store.allEntries(userId)).single;

    expect(saved.autoTimeEnabled, isNull);
  });

  test('replaces an entry that shares the same client event id', () async {
    await store.save(entry('a'));
    await store.save(
      entry('a').copyWith(status: QueuedEventStatus.synced, attempts: 2),
    );

    final all = await store.allEntries(userId);

    expect(all, hasLength(1));
    expect(all.single.status, QueuedEventStatus.synced);
    expect(all.single.attempts, 2);
  });

  test('pendingEntries returns only pending rows, oldest first', () async {
    await store.save(entry('new', createdAt: DateTime(2026, 7, 12, 10)));
    await store.save(entry('old', createdAt: DateTime(2026, 7, 12, 8)));
    await store.save(entry('done', status: QueuedEventStatus.synced));
    await store.save(entry('rejected', status: QueuedEventStatus.rejected));

    final pending = await store.pendingEntries(userId);

    expect(pending.map((e) => e.clientEventId), ['old', 'new']);
  });

  test('pendingCount counts only pending rows', () async {
    await store.save(entry('a'));
    await store.save(entry('b'));
    await store.save(entry('c', status: QueuedEventStatus.synced));

    expect(await store.pendingCount(userId), 2);
  });

  test('purgeSyncedBefore removes only old synced rows', () async {
    await store.save(
      entry(
        'old-synced',
        status: QueuedEventStatus.synced,
        createdAt: DateTime(2026, 7, 1),
      ),
    );
    await store.save(
      entry(
        'new-synced',
        status: QueuedEventStatus.synced,
        createdAt: DateTime(2026, 7, 20),
      ),
    );
    await store.save(entry('old-pending', createdAt: DateTime(2026, 7, 1)));

    await store.purgeSyncedBefore(userId, DateTime(2026, 7, 10));

    final ids = (await store.allEntries(
      userId,
    )).map((e) => e.clientEventId).toSet();
    expect(ids, {'new-synced', 'old-pending'});
  });

  test('every read is isolated to its owning user', () async {
    const other = 8;
    await store.save(entry('a-in', createdAt: DateTime(2026, 7, 12, 8)));
    await store.save(entry('a-done', status: QueuedEventStatus.synced));
    await store.save(entry('b-in', owner: other));
    await store.save(
      entry(
        'b-old-synced',
        owner: other,
        status: QueuedEventStatus.synced,
        createdAt: DateTime(2026, 7, 1),
      ),
    );

    // Account 7 only ever sees its own rows.
    expect(
      (await store.allEntries(userId)).map((e) => e.clientEventId).toSet(),
      {'a-in', 'a-done'},
    );
    expect((await store.pendingEntries(userId)).single.clientEventId, 'a-in');
    expect(await store.pendingCount(userId), 1);

    // Account 8 only ever sees its own rows.
    expect(
      (await store.allEntries(other)).map((e) => e.clientEventId).toSet(),
      {'b-in', 'b-old-synced'},
    );

    // Purging one user's synced rows never touches the other's.
    await store.purgeSyncedBefore(userId, DateTime(2026, 7, 10));
    expect(
      (await store.allEntries(other)).map((e) => e.clientEventId).toSet(),
      {'b-in', 'b-old-synced'},
    );
  });

  AttendanceQueueEntry checkOut(
    String id, {
    int owner = userId,
    QueuedEventStatus status = QueuedEventStatus.pending,
    String capturedAt = '2026-07-12T14:00:00+07:00',
  }) => entry(
    id,
    owner: owner,
    type: AttendanceEventType.checkOut,
    status: status,
    capturedAt: capturedAt,
  );

  test(
    'replacePendingCheckOut keeps only the newest pending check-out per day',
    () async {
      await store.replacePendingCheckOut(
        checkOut('co1', capturedAt: '2026-07-12T14:00:00+07:00'),
      );
      await store.replacePendingCheckOut(
        checkOut('co2', capturedAt: '2026-07-12T15:00:00+07:00'),
      );

      final all = await store.allEntries(userId);

      expect(all.map((e) => e.clientEventId), ['co2']);
      expect(await store.pendingCount(userId), 1);
    },
  );

  test(
    'replacePendingCheckOut never removes a synced or rejected row',
    () async {
      await store.save(checkOut('co-synced', status: QueuedEventStatus.synced));
      await store.save(
        checkOut('co-rejected', status: QueuedEventStatus.rejected),
      );

      await store.replacePendingCheckOut(
        checkOut('co-new', capturedAt: '2026-07-12T15:00:00+07:00'),
      );

      final ids = (await store.allEntries(
        userId,
      )).map((e) => e.clientEventId).toSet();
      expect(ids, {'co-synced', 'co-rejected', 'co-new'});
      expect(
        (await store.pendingEntries(userId)).single.clientEventId,
        'co-new',
      );
    },
  );

  test('replacePendingCheckOut is scoped per user and per date', () async {
    const other = 8;
    await store.replacePendingCheckOut(checkOut('a-12'));
    await store.replacePendingCheckOut(checkOut('b-12', owner: other));
    // Different date for account 7 -> the 07-12 pending check-out survives.
    await store.replacePendingCheckOut(
      checkOut('a-13', capturedAt: '2026-07-13T09:00:00+07:00'),
    );

    expect(
      (await store.allEntries(userId)).map((e) => e.clientEventId).toSet(),
      {'a-12', 'a-13'},
    );
    expect(
      (await store.allEntries(other)).map((e) => e.clientEventId).toSet(),
      {'b-12'},
    );
  });

  test('replacePendingCheckOut leaves a pending check-in untouched', () async {
    await store.save(entry('ci'));

    await store.replacePendingCheckOut(checkOut('co'));

    expect(
      (await store.allEntries(userId)).map((e) => e.clientEventId).toSet(),
      {'ci', 'co'},
    );
  });

  group('rejection read mark', () {
    AttendanceQueueEntry rejected(
      String id, {
      int owner = userId,
      DateTime? seenAt,
    }) => entry(id, owner: owner, status: QueuedEventStatus.rejected).copyWith(
      attempts: 2,
      lastError:
          'Check In untuk mode ini hanya dapat dilakukan hingga pukul '
          '17:00. Waktu Check In telah terlewati.',
      rejectionSeenAt: seenAt,
    );

    test('round-trips through save', () async {
      final seenAt = DateTime(2026, 12, 18, 8, 1, 2, 345);
      await store.save(rejected('r', seenAt: seenAt));
      await store.save(rejected('u'));

      final byId = {
        for (final e in await store.allEntries(userId)) e.clientEventId: e,
      };
      expect(byId['r']!.rejectionSeenAt, seenAt);
      expect(byId['u']!.rejectionSeenAt, isNull);
    });

    test('marks only the listed, unread rejections of that user, and '
        'changes nothing else', () async {
      final earlier = DateTime(2026, 12, 17, 9);
      final now = DateTime(2026, 12, 18, 8, 30);
      await store.save(rejected('listed'));
      await store.save(rejected('not-listed'));
      await store.save(entry('pending'));
      await store.save(entry('synced', status: QueuedEventStatus.synced));
      await store.save(rejected('read-before', seenAt: earlier));
      await store.save(rejected('other-user', owner: 8));

      await store.markRejectionsSeen(userId, [
        'listed',
        'pending',
        'synced',
        'read-before',
        'other-user',
      ], now);

      final byId = {
        for (final e in [
          ...await store.allEntries(userId),
          ...await store.allEntries(8),
        ])
          e.clientEventId: e,
      };
      // The read mark is the only change: status, reason and every captured
      // field are kept.
      expect(byId['listed'], rejected('listed').copyWith(rejectionSeenAt: now));
      expect(byId['not-listed'], rejected('not-listed'));
      expect(byId['pending'], entry('pending'));
      expect(byId['synced'], entry('synced', status: QueuedEventStatus.synced));
      expect(byId['read-before'], rejected('read-before', seenAt: earlier));
      expect(byId['other-user'], rejected('other-user', owner: 8));
    });

    test('an empty list changes nothing', () async {
      await store.save(rejected('r'));

      await store.markRejectionsSeen(userId, const [], DateTime(2026, 12, 18));

      expect((await store.allEntries(userId)).single, rejected('r'));
    });

    test('the read mark survives a restart of the app', () async {
      final dir = await Directory.systemTemp.createTemp('aura_seen_restart');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, 'aura_mobile.db');
      final seenAt = DateTime(2026, 12, 18, 8, 30);

      var file = await openAppDatabase(factory: databaseFactoryFfi, path: path);
      await SqfliteAttendanceQueueStore(file).save(rejected('r'));
      await SqfliteAttendanceQueueStore(
        file,
      ).markRejectionsSeen(userId, ['r'], seenAt);
      await file.close();

      file = await openAppDatabase(factory: databaseFactoryFfi, path: path);
      final reopened = await SqfliteAttendanceQueueStore(
        file,
      ).allEntries(userId);
      await file.close();
      expect(reopened.single.rejectionSeenAt, seenAt);
      expect(reopened.single.status, QueuedEventStatus.rejected);
    });
  });
}
