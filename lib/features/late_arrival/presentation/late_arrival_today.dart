/// What the Izin Datang Terlambat (IDT) screens show for today, derived from
/// the cached dashboard snapshot and the time of day.
///
/// Display only: the capture rule in `AttendanceQueueController` and the
/// backend decide. The comparisons mirror them (times cut to whole seconds, a
/// notice may be sent and the lock holds while the time is not after the
/// Master Absensi start), so the screens change exactly when the rules do.
library;

import '../../../shared/utils/indo_date.dart';
import '../../attendance/data/models/attendance_models.dart';
import '../../attendance/presentation/attendance_day.dart';
import '../data/models/late_arrival_models.dart';

/// The state of today's notice.
enum LateArrivalTodayStatus {
  /// No notice yet, and one may still be sent (before the work start).
  open,

  /// Today's notice is stored on the server.
  sent,

  /// A notice was sent, but its outcome could not be confirmed (no
  /// connection). It locks check-in like a stored one until the server
  /// confirms or clears it.
  unconfirmed,

  /// No notice, and none can be (or needs to be) sent today; see
  /// [LateArrivalToday.closedReason].
  closed,

  /// Today's schedule is not on this device (no snapshot for today).
  unknown,
}

/// Today's notice state, with what the screens show beside it.
class LateArrivalToday {
  const LateArrivalToday({
    required this.status,
    this.date,
    this.start,
    this.notice,
    this.closedReason,
  });

  final LateArrivalTodayStatus status;

  /// The snapshot's `yyyy-MM-dd` date; null when [status] is unknown.
  final String? date;

  /// The Master Absensi start on [date]; null on a non-working day.
  final DateTime? start;

  /// Today's notice, confirmed or provisional.
  final LateArrivalNoticeModel? notice;

  /// Why no notice can be sent, for a closed [status].
  final String? closedReason;

  /// The start as `HH:mm`, or "-" when there is none.
  String get startLabel => start == null ? '-' : lateArrivalClockLabel(start!);

  /// Whether a notice may be sent now: none yet, or a provisional one whose
  /// outcome is unknown, before the start. The backend keeps one per day.
  bool canSubmitAt(DateTime now) => switch (status) {
    LateArrivalTodayStatus.open => true,
    LateArrivalTodayStatus.unconfirmed =>
      start != null && !_wholeSecond(now).isAfter(start!),
    _ => false,
  };

  /// When this state next changes on its own: the first whole second after
  /// the start. Null when nothing depends on the time of day.
  DateTime? get changesAt => start?.add(const Duration(seconds: 1));
}

/// Message for a closed state after the start (decision B1).
String lateArrivalDeadlinePassedMessage(String startLabel) =>
    'Batas pengajuan adalah pukul $startLabel. Silakan lakukan Check In '
    'seperti biasa.';

/// Message for a closed state on a non-working day (mirrors the backend).
const lateArrivalNonWorkingDayMessage =
    'Hari ini bukan hari kerja, sehingga Izin Datang Terlambat tidak '
    'diperlukan.';

/// Message for a closed state while a leave covers today (decision B7,
/// mirrors the backend).
const lateArrivalLeaveTodayMessage =
    'Anda memiliki pengajuan izin/sakit untuk hari ini, sehingga tidak dapat '
    'mengajukan Izin Datang Terlambat.';

/// Message for an unknown state: no snapshot of today on the device.
const lateArrivalUnknownTodayMessage =
    'Jadwal hari ini belum tersedia di perangkat. Sambungkan ke internet, '
    'lalu tarik layar ke bawah untuk memuat ulang.';

/// Today's notice state from the cached [today] snapshot, the trusted
/// [currentDate] (`yyyy-MM-dd`, null when unknown) and [now].
///
/// [alreadyCheckedInMessage] is the closed reason once today's check-in is
/// recorded (the submit flow's own wording, passed in to keep one source).
LateArrivalToday lateArrivalToday({
  required AttendanceTodayModel? today,
  required String? currentDate,
  required DateTime now,
  required String alreadyCheckedInMessage,
}) {
  if (today == null || isOtherAttendanceDay(today.date, currentDate)) {
    return LateArrivalToday(
      status: LateArrivalTodayStatus.unknown,
      date: currentDate,
    );
  }

  final start = lateArrivalWorkStart(today);
  final notice = today.lateArrivalNotice;
  if (notice != null) {
    return LateArrivalToday(
      status: notice.unconfirmed
          ? LateArrivalTodayStatus.unconfirmed
          : LateArrivalTodayStatus.sent,
      date: today.date,
      start: start,
      notice: notice,
    );
  }

  LateArrivalToday closed(String reason) => LateArrivalToday(
    status: LateArrivalTodayStatus.closed,
    date: today.date,
    start: start,
    closedReason: reason,
  );

  if (start == null) return closed(lateArrivalNonWorkingDayMessage);
  if (today.leave != null) return closed(lateArrivalLeaveTodayMessage);
  if (today.attendance?.checkInTime != null) {
    return closed(alreadyCheckedInMessage);
  }
  if (_wholeSecond(now).isAfter(start)) {
    return closed(
      lateArrivalDeadlinePassedMessage(lateArrivalClockLabel(start)),
    );
  }
  return LateArrivalToday(
    status: LateArrivalTodayStatus.open,
    date: today.date,
    start: start,
  );
}

/// The Master Absensi start on [today]'s date, or null on a non-working day
/// or without a parseable start (`HH:mm`, seconds ignored).
DateTime? lateArrivalWorkStart(AttendanceTodayModel today) {
  if (!today.isWorkingDay) return null;
  final day = DateTime.tryParse(today.date);
  final parts = (today.workHours.start ?? '').split(':');
  if (day == null || parts.length < 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  return DateTime(day.year, day.month, day.day, hour, minute);
}

/// Whether today's check-in lock holds at [now] for a capture made then: a
/// notice (confirmed or provisional) on a working day with a start, and [now]
/// cut to whole seconds not after it. [today] must be the snapshot for
/// [now]'s day. Mirrors the capture rule for any capture after the notice.
bool lateArrivalLockHolds(AttendanceTodayModel? today, DateTime now) {
  if (today == null || today.lateArrivalNotice == null) return false;
  final start = lateArrivalWorkStart(today);
  return start != null && !_wholeSecond(now).isAfter(start);
}

/// [moment]'s time as `HH:mm`.
String lateArrivalClockLabel(DateTime moment) =>
    '${_twoDigits(moment.hour)}:${_twoDigits(moment.minute)}';

/// The wall-clock time of the server timestamp [iso] as sent, `HH:mm` (or
/// `HH:mm:ss` with [seconds]): "07:41" for "2026-12-14T07:41:26+07:00". It is
/// never converted to this device's zone, like the other server times AURA
/// shows. Null when [iso] is not such a timestamp.
String? lateArrivalServerTime(String? iso, {bool seconds = false}) {
  if (iso == null || DateTime.tryParse(iso) == null) return null;
  final match = RegExp(r'T(\d{2}):(\d{2})(?::(\d{2}))?').firstMatch(iso);
  if (match == null) return null;
  final time = '${match[1]}:${match[2]}';
  return seconds ? '$time:${match[3] ?? '00'}' : time;
}

/// The Indonesian zone name of [iso]'s offset (WIB, WITA or WIT), or null for
/// any other offset.
String? lateArrivalZoneName(String? iso) {
  if (iso == null) return null;
  final offset = RegExp(r'([+-]\d{2}):?(\d{2})$').firstMatch(iso);
  return switch ('${offset?[1]}:${offset?[2]}') {
    '+07:00' => 'WIB',
    '+08:00' => 'WITA',
    '+09:00' => 'WIT',
    _ => null,
  };
}

/// A `yyyy-MM-dd` [date] with its weekday and a three-letter month, e.g.
/// "Senin, 14 Des 2026". Returns [date] unchanged when it cannot be parsed.
String lateArrivalShortDate(String date) {
  final parsed = DateTime.tryParse(date);
  final weekday = indoWeekdayName(date);
  if (parsed == null || weekday == null) return date;
  return '$weekday, ${parsed.day} '
      '${indoMonthName(parsed.month).substring(0, 3)} ${parsed.year}';
}

DateTime _wholeSecond(DateTime moment) {
  final local = moment.toLocal();
  return DateTime(
    local.year,
    local.month,
    local.day,
    local.hour,
    local.minute,
    local.second,
  );
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');
