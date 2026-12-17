import '../../attendance/data/models/attendance_models.dart';
import 'models/late_arrival_models.dart';

/// Whether [notice] is a notice the server has confirmed (not a provisional
/// one written while the outcome of a submission was unknown).
bool isConfirmedLateArrivalNotice(LateArrivalNoticeModel? notice) =>
    notice != null && !notice.unconfirmed;

/// [fresh], keeping today's confirmed Izin Datang Terlambat notice from
/// [cached] when [fresh] is a snapshot of the same date that lacks it.
///
/// A notice can never be cancelled or deleted, so a same-date payload without
/// a confirmed notice the device already knows was fetched before the
/// submission (a load already in flight) and is stale on that point. A
/// provisional (unconfirmed) notice is never kept: the server's snapshot
/// decides whether it exists. Snapshots of another date, and payloads that
/// carry a notice themselves, are returned unchanged.
AttendanceDashboardModel keepKnownLateArrivalNotice({
  required AttendanceDashboardModel? cached,
  required AttendanceDashboardModel fresh,
}) {
  if (fresh.today.lateArrivalNotice != null) return fresh;
  final known = cached?.today.lateArrivalNotice;
  if (cached == null ||
      !isConfirmedLateArrivalNotice(known) ||
      cached.today.date != fresh.today.date) {
    return fresh;
  }
  return fresh.copyWith(today: fresh.today.copyWith(lateArrivalNotice: known));
}
