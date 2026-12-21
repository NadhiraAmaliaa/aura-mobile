import 'dart:io';

import 'package:aura_mobile/core/database/app_database.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Upgrading the on-device database to version 7 (the read mark of a rejected
// capture's notice) must keep every queued capture, and every other cached
// table, exactly as it was. These tests build the older schemas verbatim on a
// real file, fill them, and open them with the app's current code.

/// The schema installed by AURA 1.0.0+1 and 1.1.0+2 builds (database version
/// 6, commit 7cb3be6), verbatim.
Future<void> _createV6(Database db, int version) async {
  await db.execute('''
    CREATE TABLE attendance_queue (
      client_event_id   TEXT PRIMARY KEY,
      user_id           INTEGER,
      event_type        TEXT NOT NULL,
      work_mode         TEXT,
      latitude          TEXT,
      longitude         TEXT,
      captured_at       TEXT NOT NULL,
      office_id         INTEGER,
      office_name       TEXT,
      office_latitude   TEXT,
      office_longitude  TEXT,
      office_radius     INTEGER,
      auto_time_enabled INTEGER,
      status            TEXT NOT NULL DEFAULT 'pending',
      attempts          INTEGER NOT NULL DEFAULT 0,
      last_error        TEXT,
      created_at        TEXT NOT NULL,
      synced_at         TEXT
    )
  ''');
  await db.execute(
    'CREATE INDEX idx_attendance_queue_user_status_created '
    'ON attendance_queue (user_id, status, created_at)',
  );
  await db.execute('''
    CREATE TABLE office_config_cache (
      id         INTEGER PRIMARY KEY,
      name       TEXT NOT NULL,
      latitude   REAL NOT NULL,
      longitude  REAL NOT NULL,
      radius     INTEGER NOT NULL,
      cached_at  TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE office_config_meta (
      id         INTEGER PRIMARY KEY,
      synced_at  TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE dashboard_cache (
      user_id    INTEGER PRIMARY KEY,
      payload    TEXT NOT NULL,
      cached_at  TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE leave_list_cache (
      user_id    INTEGER NOT NULL,
      filter     TEXT NOT NULL,
      payload    TEXT NOT NULL,
      cached_at  TEXT NOT NULL,
      PRIMARY KEY (user_id, filter)
    )
  ''');
  await db.execute('''
    CREATE TABLE trusted_time_anchor (
      server_time_utc  TEXT NOT NULL,
      monotonic_ms     INTEGER NOT NULL,
      boot_count       INTEGER
    )
  ''');
}

/// The first schema (database version 1): the queue, before captures were
/// owned by a user, and the office cache.
Future<void> _createV1(Database db, int version) async {
  await db.execute('''
    CREATE TABLE attendance_queue (
      client_event_id   TEXT PRIMARY KEY,
      event_type        TEXT NOT NULL,
      work_mode         TEXT,
      latitude          TEXT,
      longitude         TEXT,
      captured_at       TEXT NOT NULL,
      office_id         INTEGER,
      office_name       TEXT,
      office_latitude   TEXT,
      office_longitude  TEXT,
      office_radius     INTEGER,
      auto_time_enabled INTEGER,
      status            TEXT NOT NULL DEFAULT 'pending',
      attempts          INTEGER NOT NULL DEFAULT 0,
      last_error        TEXT,
      created_at        TEXT NOT NULL,
      synced_at         TEXT
    )
  ''');
  await db.execute(
    'CREATE INDEX idx_attendance_queue_status_created '
    'ON attendance_queue (status, created_at)',
  );
  await db.execute('''
    CREATE TABLE office_config_cache (
      id         INTEGER PRIMARY KEY,
      name       TEXT NOT NULL,
      latitude   REAL NOT NULL,
      longitude  REAL NOT NULL,
      radius     INTEGER NOT NULL,
      cached_at  TEXT NOT NULL
    )
  ''');
}

/// Queued captures as a version 6 install holds them: every status, both
/// users, a row from before captures had an owner, empty optional fields and
/// reasons with characters that must survive byte for byte.
const _v6Queue = <Map<String, Object?>>[
  {
    'client_event_id': 'pending-wfo',
    'user_id': 7,
    'event_type': 'check_in',
    'work_mode': 'wfo',
    'latitude': '-6.8516719',
    'longitude': '107.5831051',
    'captured_at': '2026-12-17T19:21:05+07:00',
    'office_id': 5,
    'office_name': 'Kantor Pusat',
    'office_latitude': '-6.8516000',
    'office_longitude': '107.5831000',
    'office_radius': 200,
    'auto_time_enabled': 1,
    'status': 'pending',
    'attempts': 3,
    'last_error': 'No internet connection.',
    'created_at': '2026-12-17T19:21:05.123456',
    'synced_at': null,
  },
  {
    'client_event_id': 'synced-out',
    'user_id': 7,
    'event_type': 'check_out',
    'work_mode': null,
    'latitude': '-6.8516719',
    'longitude': '107.5831051',
    'captured_at': '2026-12-16T17:02:44+07:00',
    'office_id': null,
    'office_name': null,
    'office_latitude': null,
    'office_longitude': null,
    'office_radius': null,
    'auto_time_enabled': 0,
    'status': 'synced',
    'attempts': 1,
    'last_error': null,
    'created_at': '2026-12-16T17:02:44.000',
    'synced_at': '2026-12-16T17:02:45.500',
  },
  {
    'client_event_id': 'rejected-late',
    'user_id': 7,
    'event_type': 'check_in',
    'work_mode': 'wfh',
    'latitude': null,
    'longitude': null,
    'captured_at': '2026-12-15T18:00:00+07:00',
    'office_id': null,
    'office_name': null,
    'office_latitude': null,
    'office_longitude': null,
    'office_radius': null,
    'auto_time_enabled': null,
    'status': 'rejected',
    'attempts': 2,
    'last_error':
        'Check In untuk mode ini hanya dapat dilakukan hingga pukul 17:00. '
        'Waktu Check In telah terlewati.',
    'created_at': '2026-12-15T18:00:00.000',
    'synced_at': null,
  },
  {
    'client_event_id': 'rejected-other-user',
    'user_id': 8,
    'event_type': 'check_out',
    'work_mode': null,
    'latitude': '3.5952000',
    'longitude': '98.6722000',
    'captured_at': '2026-12-14T16:30:00+08:00',
    'office_id': 9,
    'office_name': 'Kebun "Sei Mangkei" — Unit 2',
    'office_latitude': '3.5900000',
    'office_longitude': '98.6700000',
    'office_radius': 150,
    'auto_time_enabled': 1,
    'status': 'rejected',
    'attempts': 1,
    'last_error':
        "Anda berada di luar radius lokasi kantor. Jarak ±1.234 m (radius "
        "150 m) ✓ 'kutip'",
    'created_at': '2026-12-14T16:30:00.000',
    'synced_at': null,
  },
  {
    'client_event_id': 'legacy-no-owner',
    'user_id': null,
    'event_type': 'check_in',
    'work_mode': 'dinas',
    'latitude': null,
    'longitude': null,
    'captured_at': '2026-07-12T14:03:07+07:00',
    'office_id': null,
    'office_name': null,
    'office_latitude': null,
    'office_longitude': null,
    'office_radius': null,
    'auto_time_enabled': null,
    'status': 'pending',
    'attempts': 0,
    'last_error': null,
    'created_at': '2026-07-12T14:03:07.000',
    'synced_at': null,
  },
];

/// Every other table a version 6 install holds, with content.
const _v6Others = <String, List<Map<String, Object?>>>{
  'office_config_cache': [
    {
      'id': 5,
      'name': 'Kantor Pusat',
      'latitude': -6.8516,
      'longitude': 107.5831,
      'radius': 200,
      'cached_at': '2026-12-16T07:00:00.000',
    },
    {
      'id': 9,
      'name': 'Kebun Sei Mangkei',
      'latitude': 3.59,
      'longitude': 98.67,
      'radius': 150,
      'cached_at': '2026-12-16T07:00:00.000',
    },
  ],
  'office_config_meta': [
    {'id': 1, 'synced_at': '2026-12-16T07:00:00.000'},
  ],
  'dashboard_cache': [
    {
      'user_id': 7,
      'payload': '{"today":{"date":"2026-12-16","is_working_day":true}}',
      'cached_at': '2026-12-16T17:03:00.000',
    },
    {
      'user_id': 8,
      'payload': '{"today":{"date":"2026-12-14"}}',
      'cached_at': '2026-12-14T16:31:00.000',
    },
  ],
  'leave_list_cache': [
    {
      'user_id': 7,
      'filter': 'pending',
      'payload': '{"data":[]}',
      'cached_at': '2026-12-16T08:00:00.000',
    },
    {
      'user_id': 7,
      'filter': 'history',
      'payload': '{"data":[{"id":3}]}',
      'cached_at': '2026-12-16T08:00:00.000',
    },
  ],
  'trusted_time_anchor': [
    {
      'server_time_utc': '2026-12-16T10:03:00.000Z',
      'monotonic_ms': 987654321,
      'boot_count': 42,
    },
  ],
};

/// Every row of [table], in storage order.
Future<List<Map<String, Object?>>> _rows(Database db, String table) =>
    db.rawQuery('SELECT * FROM $table ORDER BY rowid');

/// Name, type, NOT NULL, default and key of every column of [table], in
/// order.
Future<List<String>> _columns(Database db, String table) async => [
  for (final column in await db.rawQuery('PRAGMA table_info($table)'))
    '${column['name']} ${column['type']} notnull=${column['notnull']} '
        'default=${column['dflt_value']} pk=${column['pk']}',
];

Future<Set<String>> _indexes(Database db, String table) async => {
  for (final index in await db.rawQuery('PRAGMA index_list($table)'))
    index['name']! as String,
};

Future<int> _version(Database db) async =>
    (await db.rawQuery('PRAGMA user_version')).single.values.single! as int;

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('aura_db_upgrade');
    dbPath = p.join(tempDir.path, 'aura_mobile.db');
  });

  tearDown(() async {
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  /// A version 6 database at [dbPath], filled with [_v6Queue] and
  /// [_v6Others].
  Future<void> installV6() async {
    final db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(version: 6, onCreate: _createV6),
    );
    for (final row in _v6Queue) {
      await db.insert('attendance_queue', row);
    }
    for (final MapEntry(key: table, value: rows) in _v6Others.entries) {
      for (final row in rows) {
        await db.insert(table, row);
      }
    }
    await db.close();
  }

  group('version 6 to 7', () {
    test('keeps every queued capture byte for byte and only adds the read '
        'mark', () async {
      await installV6();

      final db = await openAppDatabase(
        factory: databaseFactoryFfi,
        path: dbPath,
      );
      addTearDown(db.close);

      expect(await _version(db), 7);
      final queue = await _rows(db, 'attendance_queue');
      expect(queue, hasLength(_v6Queue.length));
      for (var i = 0; i < _v6Queue.length; i++) {
        final before = _v6Queue[i];
        final after = queue[i];
        // Every column version 6 had, with the very same value.
        expect({
          for (final column in before.keys) column: after[column],
        }, before);
        // Plus the one new column, and nothing else.
        expect(after.keys.toSet(), {...before.keys, 'rejection_seen_at'});
      }
    });

    test('marks only the rejections already there as read', () async {
      await installV6();

      final db = await openAppDatabase(
        factory: databaseFactoryFfi,
        path: dbPath,
      );
      addTearDown(db.close);

      final marks = {
        for (final row in await _rows(db, 'attendance_queue'))
          row['client_event_id']: row['rejection_seen_at'],
      };
      expect(marks['rejected-late'], isA<String>());
      expect(DateTime.tryParse(marks['rejected-late']! as String), isNotNull);
      expect(marks['rejected-other-user'], isA<String>());
      expect(marks['pending-wfo'], isNull);
      expect(marks['synced-out'], isNull);
      expect(marks['legacy-no-owner'], isNull);
    });

    test('leaves every other table exactly as it was', () async {
      await installV6();

      final db = await openAppDatabase(
        factory: databaseFactoryFfi,
        path: dbPath,
      );
      addTearDown(db.close);

      for (final MapEntry(key: table, value: rows) in _v6Others.entries) {
        expect(await _rows(db, table), rows, reason: table);
      }
      expect(
        await _indexes(db, 'attendance_queue'),
        contains('idx_attendance_queue_user_status_created'),
      );
    });

    test('ends with the same schema as a fresh install', () async {
      await installV6();
      final upgraded = await openAppDatabase(
        factory: databaseFactoryFfi,
        path: dbPath,
      );
      addTearDown(upgraded.close);
      final fresh = await openAppDatabase(
        factory: databaseFactoryFfi,
        path: p.join(tempDir.path, 'fresh.db'),
      );
      addTearDown(fresh.close);

      for (final table in ['attendance_queue', ..._v6Others.keys]) {
        expect(
          await _columns(upgraded, table),
          await _columns(fresh, table),
          reason: table,
        );
        expect(
          await _indexes(upgraded, table),
          await _indexes(fresh, table),
          reason: table,
        );
      }
    });

    test('the queue still works after the upgrade: pending captures sync, '
        'old rejections stay read, a new one is unread', () async {
      await installV6();

      final db = await openAppDatabase(
        factory: databaseFactoryFfi,
        path: dbPath,
      );
      addTearDown(db.close);
      final store = SqfliteAttendanceQueueStore(db);

      final pending = await store.pendingEntries(7);
      expect(pending.single.clientEventId, 'pending-wfo');
      expect(pending.single.officeName, 'Kantor Pusat');
      expect(pending.single.autoTimeEnabled, isTrue);
      expect(pending.single.attempts, 3);

      final old = (await store.allEntries(
        7,
      )).firstWhere((e) => e.clientEventId == 'rejected-late');
      expect(old.status, QueuedEventStatus.rejected);
      expect(old.lastError, _v6Queue[2]['last_error']);
      expect(old.rejectionSeenAt, isNotNull);

      await store.save(
        pending.single.copyWith(
          clientEventId: 'rejected-after-upgrade',
          status: QueuedEventStatus.rejected,
          lastError: 'Anda sudah melakukan check in hari ini.',
        ),
      );
      final fresh = (await store.allEntries(
        7,
      )).firstWhere((e) => e.clientEventId == 'rejected-after-upgrade');
      expect(fresh.rejectionSeenAt, isNull);
    });

    test('a failed upgrade keeps version 6 and every row', () async {
      await installV6();
      // Make the upgrade fail half way, after the new column was added.
      var db = await databaseFactoryFfi.openDatabase(dbPath);
      await db.execute(
        'CREATE TRIGGER block_update BEFORE UPDATE ON attendance_queue '
        "BEGIN SELECT RAISE(ABORT, 'blocked'); END",
      );
      await db.close();

      await expectLater(
        openAppDatabase(factory: databaseFactoryFfi, path: dbPath),
        throwsA(anything),
      );

      db = await databaseFactoryFfi.openDatabase(dbPath);
      addTearDown(db.close);
      expect(await _version(db), 6);
      final queue = await _rows(db, 'attendance_queue');
      expect(queue, _v6Queue);
      expect(queue.first.containsKey('rejection_seen_at'), isFalse);
    });
  });

  test('version 1 to 7: queued captures survive every step', () async {
    var db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(version: 1, onCreate: _createV1),
    );
    final v1Rows = [
      for (final row in [_v6Queue[0], _v6Queue[2]]) {...row}..remove('user_id'),
    ];
    for (final row in v1Rows) {
      await db.insert('attendance_queue', row);
    }
    await db.insert(
      'office_config_cache',
      _v6Others['office_config_cache']![0],
    );
    await db.close();

    db = await openAppDatabase(factory: databaseFactoryFfi, path: dbPath);
    addTearDown(db.close);

    expect(await _version(db), 7);
    final queue = await _rows(db, 'attendance_queue');
    expect(queue, hasLength(v1Rows.length));
    for (var i = 0; i < v1Rows.length; i++) {
      expect({
        for (final column in v1Rows[i].keys) column: queue[i][column],
      }, v1Rows[i]);
      // Captures from before owners existed stay ownerless, as version 3 left
      // them.
      expect(queue[i]['user_id'], isNull);
    }
    expect(queue[1]['rejection_seen_at'], isA<String>());
    expect(queue[0]['rejection_seen_at'], isNull);
    expect(await _rows(db, 'office_config_cache'), [
      _v6Others['office_config_cache']![0],
    ]);
    // The office cache counts as fetched (version 4), and every later table
    // exists.
    expect(await _rows(db, 'office_config_meta'), hasLength(1));
    for (final table in [
      'dashboard_cache',
      'leave_list_cache',
      'trusted_time_anchor',
    ]) {
      expect(await _rows(db, table), isEmpty, reason: table);
    }
  });
}
