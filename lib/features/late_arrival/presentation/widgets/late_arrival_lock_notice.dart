import 'package:flutter/material.dart';

import '../../../../shared/widgets/aura_notice.dart';
import '../../../attendance/data/models/attendance_models.dart';
import '../../../attendance/presentation/attendance_day.dart';
import '../late_arrival_today.dart';
import 'late_arrival_clock.dart';
import 'late_arrival_visuals.dart';

/// The Presensi page's notice while today's Izin Datang Terlambat lock holds:
/// Check In opens after the Master Absensi start. The lock itself still covers
/// Check Out too (see the capture rule); the text names Check In only, as the
/// action that comes first. A provisional
/// notice (outcome unconfirmed) says so and how to update it.
///
/// Informational only: the buttons stay as they are, and a capture during the
/// lock is refused by the capture rule with its own dialog. Shows nothing
/// without a notice for today, and goes away on its own after the start.
class LateArrivalLockNotice extends StatelessWidget {
  const LateArrivalLockNotice({super.key, required this.today});

  /// The cached dashboard snapshot, of any day.
  final AttendanceTodayModel? today;

  @override
  Widget build(BuildContext context) {
    final today = this.today;
    final notice = today?.lateArrivalNotice;
    final start = today == null ? null : lateArrivalWorkStart(today);
    if (today == null || notice == null || start == null) {
      return const SizedBox.shrink();
    }

    final label = lateArrivalClockLabel(start);
    return LateArrivalClock(
      changesAt: start.add(const Duration(seconds: 1)),
      builder: (context, now) {
        // As the capture rule: only the snapshot of now's day locks.
        if (today.date != attendanceDateKey(now) ||
            !lateArrivalLockHolds(today, now)) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: notice.unconfirmed
              ? LateArrivalNotice(
                  colors: AuraNotice.warning,
                  icon: Icons.sync_problem_rounded,
                  title: 'Izin Datang Terlambat belum terkonfirmasi',
                  body:
                      'Check In dikunci sampai lewat pukul $label, atau '
                      'sambungkan ke internet untuk memperbarui status.',
                )
              : LateArrivalNotice(
                  colors: AuraNotice.warning,
                  icon: Icons.lock_clock_outlined,
                  title: 'Izin Datang Terlambat aktif',
                  body:
                      'Check In hanya dapat dilakukan setelah pukul $label.',
                ),
        );
      },
    );
  }
}
