import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/late_arrival/data/models/late_arrival_models.dart';
import 'package:aura_mobile/features/late_arrival/presentation/late_arrival_today.dart';
import 'package:aura_mobile/features/late_arrival/presentation/providers/late_arrival_submit_notifier.dart';
import 'package:flutter_test/flutter_test.dart';

const _notice = LateArrivalNoticeModel(
  id: 9,
  date: '2026-12-14',
  reason: 'Ban motor bocor di jalan.',
  submittedAt: '2026-12-14T07:41:26+07:00',
);

AttendanceTodayModel _today({
  String date = '2026-12-14',
  bool workingDay = true,
  String? start = '08:00',
  LateArrivalNoticeModel? notice,
  TodayLeaveModel? leave,
  String? checkIn,
}) => AttendanceTodayModel(
  date: date,
  isWorkingDay: workingDay,
  workHours: WorkHoursModel(start: start, end: '17:00'),
  leave: leave,
  attendance: checkIn == null
      ? null
      : AttendanceModel(
          id: 1,
          checkInTime: checkIn,
          status: 'present',
          statusLabel: 'Hadir',
        ),
  lateArrivalNotice: notice,
);

DateTime _at(int hour, int minute, [int second = 0, int millisecond = 0]) =>
    DateTime(2026, 12, 14, hour, minute, second, millisecond);

LateArrivalToday _view(
  AttendanceTodayModel? today,
  DateTime now, {
  String? currentDate = '2026-12-14',
}) => lateArrivalToday(
  today: today,
  currentDate: currentDate,
  now: now,
  alreadyCheckedInMessage: lateArrivalAlreadyCheckedInMessage,
);

void main() {
  group('today status', () {
    test('open before the start, through the start second itself', () {
      for (final now in [
        _at(6, 0),
        _at(7, 59, 59),
        _at(8, 0),
        _at(8, 0, 0, 900),
      ]) {
        final view = _view(_today(), now);
        expect(view.status, LateArrivalTodayStatus.open, reason: '$now');
        expect(view.canSubmitAt(now), isTrue);
        expect(view.startLabel, '08:00');
      }
    });

    test('closed from the first second after the start (decision B1)', () {
      final view = _view(_today(), _at(8, 0, 1));
      expect(view.status, LateArrivalTodayStatus.closed);
      expect(view.canSubmitAt(_at(8, 0, 1)), isFalse);
      expect(
        view.closedReason,
        'Batas pengajuan adalah pukul 08:00. Silakan lakukan Check In '
        'seperti biasa.',
      );
    });

    test('follows the Master Absensi start, never a fixed 08:00', () {
      final today = _today(start: '07:30:00');
      expect(_view(today, _at(7, 30)).status, LateArrivalTodayStatus.open);
      final closed = _view(today, _at(7, 30, 1));
      expect(closed.status, LateArrivalTodayStatus.closed);
      expect(closed.closedReason, contains('pukul 07:30.'));
      expect(closed.startLabel, '07:30');
    });

    test('a stored notice is sent, at any time of day', () {
      for (final now in [_at(7, 50), _at(9, 0)]) {
        final view = _view(_today(notice: _notice), now);
        expect(view.status, LateArrivalTodayStatus.sent);
        expect(view.notice, _notice);
        expect(view.canSubmitAt(now), isFalse);
      }
    });

    test(
      'a provisional notice is unconfirmed; resend only before the start',
      () {
        final today = _today(
          notice: _notice.copyWith(id: 0, unconfirmed: true),
        );
        final before = _view(today, _at(7, 50));
        expect(before.status, LateArrivalTodayStatus.unconfirmed);
        expect(before.canSubmitAt(_at(8, 0)), isTrue);
        expect(before.canSubmitAt(_at(8, 0, 1)), isFalse);
      },
    );

    test('closed on a non-working day or without a start', () {
      for (final today in [_today(workingDay: false), _today(start: null)]) {
        final view = _view(today, _at(7, 0));
        expect(view.status, LateArrivalTodayStatus.closed);
        expect(view.closedReason, lateArrivalNonWorkingDayMessage);
        expect(view.startLabel, '-');
      }
    });

    test('closed while an approved leave covers today (decision B7)', () {
      final view = _view(
        _today(
          leave: const TodayLeaveModel(type: 'izin', typeLabel: 'Izin'),
        ),
        _at(7, 0),
      );
      expect(view.status, LateArrivalTodayStatus.closed);
      expect(view.closedReason, lateArrivalLeaveTodayMessage);
    });

    test('closed once today is checked in', () {
      final view = _view(_today(checkIn: '07:10'), _at(7, 20));
      expect(view.status, LateArrivalTodayStatus.closed);
      expect(view.closedReason, lateArrivalAlreadyCheckedInMessage);
    });

    test('unknown without a snapshot, or with another day\'s', () {
      expect(_view(null, _at(7, 0)).status, LateArrivalTodayStatus.unknown);
      final stale = _view(
        _today(date: '2026-12-13'),
        _at(7, 0),
        currentDate: '2026-12-14',
      );
      expect(stale.status, LateArrivalTodayStatus.unknown);
      expect(stale.date, '2026-12-14');
      // Without a trusted date the snapshot is used as is.
      expect(
        _view(_today(), _at(7, 0), currentDate: null).status,
        LateArrivalTodayStatus.open,
      );
    });

    test('changes on its own one second after the start', () {
      expect(_view(_today(), _at(7, 0)).changesAt, _at(8, 0, 1));
      expect(_view(_today(workingDay: false), _at(7, 0)).changesAt, isNull);
    });
  });

  group('lateArrivalLockHolds (as the capture rule)', () {
    test('holds with a notice through 08:00:00 and ends at 08:00:01', () {
      final today = _today(notice: _notice);
      expect(lateArrivalLockHolds(today, _at(7, 59, 59)), isTrue);
      expect(lateArrivalLockHolds(today, _at(8, 0)), isTrue);
      expect(lateArrivalLockHolds(today, _at(8, 0, 0, 999)), isTrue);
      expect(lateArrivalLockHolds(today, _at(8, 0, 1)), isFalse);
    });

    test('a provisional notice locks the same way', () {
      final today = _today(notice: _notice.copyWith(unconfirmed: true));
      expect(lateArrivalLockHolds(today, _at(7, 59)), isTrue);
      expect(lateArrivalLockHolds(today, _at(8, 0, 1)), isFalse);
    });

    test('never without a notice, a working day or a start', () {
      expect(lateArrivalLockHolds(null, _at(7, 0)), isFalse);
      expect(lateArrivalLockHolds(_today(), _at(7, 0)), isFalse);
      expect(
        lateArrivalLockHolds(
          _today(notice: _notice, workingDay: false),
          _at(7, 0),
        ),
        isFalse,
      );
      expect(
        lateArrivalLockHolds(_today(notice: _notice, start: null), _at(7, 0)),
        isFalse,
      );
    });
  });

  group('formatting', () {
    test('server times are shown as sent, never converted', () {
      const iso = '2026-12-14T07:41:26+07:00';
      expect(lateArrivalServerTime(iso), '07:41');
      expect(lateArrivalServerTime(iso, seconds: true), '07:41:26');
      expect(lateArrivalZoneName(iso), 'WIB');
      // A device in another zone still reads the server's wall clock.
      expect(lateArrivalServerTime('2026-12-14T23:59:00+07:00'), '23:59');
      expect(lateArrivalZoneName('2026-12-14T07:41:26+08:00'), 'WITA');
      expect(lateArrivalZoneName('2026-12-14T07:41:26+09:00'), 'WIT');
      expect(lateArrivalZoneName('2026-12-14T00:41:26Z'), isNull);
      expect(lateArrivalServerTime(null), isNull);
      expect(lateArrivalServerTime('kemarin'), isNull);
    });

    test('short dates keep the weekday and a three-letter month', () {
      expect(lateArrivalShortDate('2026-12-14'), 'Senin, 14 Des 2026');
      expect(lateArrivalShortDate('2026-11-23'), 'Senin, 23 Nov 2026');
      expect(lateArrivalShortDate('bukan-tanggal'), 'bukan-tanggal');
    });
  });
}
