import 'dart:convert';

import 'package:aura_mobile/core/database/app_database.dart';
import 'package:aura_mobile/features/attendance/data/local/dashboard_cache_store.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The backend `LateArrivalNoticeResource` as sent by the API.
const _noticeJson = <String, dynamic>{
  'id': 9,
  'code': 'IDT',
  'date': '2026-07-12',
  'reason': 'Ban motor bocor di jalan.',
  'has_attachment': true,
  'attachment_name': 'surat.pdf',
  'submitted_at': '2026-07-12T07:40:00+07:00',
};

Map<String, dynamic> _todayJson({Map<String, dynamic>? notice}) => {
  'date': '2026-07-12',
  'is_working_day': true,
  'work_hours': {'start': '08:00', 'end': '17:00'},
  'attendance': null,
  'leave': null,
  'late_arrival_notice': ?notice,
};

void main() {
  group('Izin Datang Terlambat JSON', () {
    test('parses the backend resource', () {
      final notice = LateArrivalNoticeModel.fromJson(_noticeJson);

      expect(notice.id, 9);
      expect(notice.code, 'IDT');
      expect(notice.date, '2026-07-12');
      expect(notice.hasAttachment, isTrue);
      expect(notice.attachmentName, 'surat.pdf');
      expect(notice.submittedAt, '2026-07-12T07:40:00+07:00');
      // Device-only flag: the server never sends it.
      expect(notice.unconfirmed, isFalse);
    });

    test("today's snapshot carries the notice", () {
      final today = AttendanceTodayModel.fromJson(
        _todayJson(notice: _noticeJson),
      );

      expect(today.lateArrivalNotice?.id, 9);
    });

    test('a payload from an older backend has no notice', () {
      final json = _todayJson()..remove('late_arrival_notice');

      expect(AttendanceTodayModel.fromJson(json).lateArrivalNotice, isNull);
    });

    test('an explicit null notice reads as none', () {
      final json = _todayJson()..['late_arrival_notice'] = null;

      expect(AttendanceTodayModel.fromJson(json).lateArrivalNotice, isNull);
    });
  });

  group('cached dashboard across app restarts and APK updates', () {
    late Database db;

    setUpAll(sqfliteFfiInit);

    setUp(() async {
      db = await openAppDatabase(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
    });

    tearDown(() async => db.close());

    test(
      'the notice survives a restart (a new store on the same database)',
      () async {
        final dashboard = AttendanceDashboardModel(
          today: AttendanceTodayModel.fromJson(_todayJson(notice: _noticeJson)),
          summary: const MonthlySummaryModel(month: '2026-07'),
        );
        await SqfliteDashboardCacheStore(db).save(7, dashboard);

        final reopened = await SqfliteDashboardCacheStore(db).read(7);

        expect(reopened, dashboard);
        expect(
          reopened!.today.lateArrivalNotice?.submittedAt,
          '2026-07-12T07:40:00+07:00',
        );
      },
    );

    test('a provisional notice survives a restart unchanged', () async {
      final provisional = LateArrivalNoticeModel.fromJson(
        _noticeJson,
      ).copyWith(id: 0, unconfirmed: true);
      final dashboard = AttendanceDashboardModel(
        today: AttendanceTodayModel.fromJson(
          _todayJson(),
        ).copyWith(lateArrivalNotice: provisional),
        summary: const MonthlySummaryModel(month: '2026-07'),
      );
      await SqfliteDashboardCacheStore(db).save(7, dashboard);

      final reopened = await SqfliteDashboardCacheStore(db).read(7);

      expect(reopened!.today.lateArrivalNotice, provisional);
      expect(reopened.today.lateArrivalNotice!.unconfirmed, isTrue);
    });

    test('a snapshot cached by an older app build still loads', () async {
      // The exact payload shape older builds wrote: no late_arrival_notice key.
      final legacyPayload = jsonEncode({
        'today': _todayJson()..remove('late_arrival_notice'),
        'summary': {'month': '2026-07', 'hadir': 4},
      });
      await db.insert(dashboardCacheTable, {
        'user_id': 7,
        'payload': legacyPayload,
        'cached_at': DateTime(2026, 7, 12, 7).toIso8601String(),
      });

      final cached = await SqfliteDashboardCacheStore(db).read(7);

      expect(cached, isNotNull);
      expect(cached!.today.lateArrivalNotice, isNull);
      expect(cached.summary.hadir, 4);
    });

    test('this feature adds no local database version', () async {
      // Version 7 is the rejection notice's read mark (its own upgrade tests
      // are in app_database_upgrade_test.dart); the notice itself only rides
      // in the cached dashboard, so it needs no version of its own.
      expect(await db.getVersion(), 7);
    });
  });
}
