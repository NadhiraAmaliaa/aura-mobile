import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/utils/indo_date.dart';
import '../../../../shared/widgets/aura_dialog.dart';
import '../../data/local/attendance_queue_entry.dart';
import '../providers/attendance_queue_controller.dart';

/// Title of the rejected-attendance dialog.
const rejectedAttendanceTitle = 'Absensi Tidak Tercatat';

/// Opening line of the rejected-attendance dialog.
const rejectedAttendanceIntro =
    'Absensi berikut tersimpan di perangkat, tetapi ditolak server saat '
    'dikirim.';

/// The reason shown when the server sent none.
const rejectedAttendanceFallbackReason = 'Server menolak absensi ini.';

/// The dialog's only action, which marks the shown rejections as read.
const rejectedAttendanceAcknowledge = 'Mengerti';

/// The dialog's text for [entries] (oldest first): the intro, then per capture
/// its type and work mode, its day and time as recorded on the device, and the
/// server's reason, as given.
String rejectedAttendanceMessage(List<AttendanceQueueEntry> entries) => [
  rejectedAttendanceIntro,
  for (final entry in entries)
    [
      _typeLabel(entry),
      _momentLabel(entry),
      'Alasan: ${_reason(entry)}',
    ].join('\n'),
].join('\n\n');

String _typeLabel(AttendanceQueueEntry entry) {
  final type = switch (entry.type) {
    AttendanceEventType.checkIn => 'Check In',
    AttendanceEventType.checkOut => 'Check Out',
  };
  final mode = switch (entry.workMode) {
    'wfo' => 'WFO',
    'wfh' => 'WFH',
    'dinas' => 'Dinas',
    _ => null,
  };
  return mode == null ? type : '$type · $mode';
}

/// "Kamis, 17 Desember 2026 · 19:21 WIB": the capture's own wall clock as it
/// was recorded (its `captured_at`), never converted to another zone.
String _momentLabel(AttendanceQueueEntry entry) {
  final match = RegExp(
    r'^(\d{4}-\d{2}-\d{2})T(\d{2}):(\d{2})',
  ).firstMatch(entry.capturedAt);
  if (match == null || DateTime.tryParse(entry.capturedAt) == null) {
    final local = entry.createdAt;
    final date =
        '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
    return '${formatIndoDateWithWeekday(date)} · '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }
  final zone = switch (RegExp(
    r'([+-]\d{2}):?(\d{2})$',
  ).firstMatch(entry.capturedAt)) {
    final offset? => switch ('${offset[1]}:${offset[2]}') {
      '+07:00' => ' WIB',
      '+08:00' => ' WITA',
      '+09:00' => ' WIT',
      _ => '',
    },
    null => '',
  };
  return '${formatIndoDateWithWeekday(match[1]!)} · '
      '${match[2]}:${match[3]}$zone';
}

String _reason(AttendanceQueueEntry entry) {
  final reason = entry.lastError?.trim();
  return reason == null || reason.isEmpty
      ? rejectedAttendanceFallbackReason
      : reason;
}

/// Tells the user, in a dialog, about every capture the server rejected that
/// they have not read about yet, until they tap "Mengerti". Wraps a whole page
/// (Home and Presensi).
///
/// The dialog follows the stored queue, not the moment of a sync: a rejection
/// from a background sync, or one from before the app was closed, is shown the
/// next time the page is on screen. It is shown only while
///
///  * the page is the top route, so it never covers (or is popped by) another
///    page, and two pages hosting it never show it twice;
///  * the app is in the foreground; and
///  * this page is not already showing it.
///
/// It cannot be dismissed by Back or by tapping outside: "Mengerti" marks the
/// rejections it shows as read, for good ([AttendanceQueueController
/// .acknowledgeRejections]); the rejections themselves are kept. One that
/// arrives while the dialog is open is shown in the next one.
class RejectedAttendanceNotice extends ConsumerStatefulWidget {
  const RejectedAttendanceNotice({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<RejectedAttendanceNotice> createState() =>
      _RejectedAttendanceNoticeState();
}

class _RejectedAttendanceNoticeState
    extends ConsumerState<RejectedAttendanceNotice> {
  late final AppLifecycleListener _lifecycle;

  /// The dialog is open (from this page).
  bool _showing = false;

  /// A check is already waiting for the end of the frame.
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _scheduleCheck);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Checks after the current frame, when the route and the lifecycle are
  /// settled, and makes sure that frame comes.
  void _scheduleCheck() {
    if (_scheduled) return;
    _scheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      unawaited(_showIfDue());
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  bool get _isForeground => switch (SchedulerBinding.instance.lifecycleState) {
    null || AppLifecycleState.resumed => true,
    _ => false,
  };

  Future<void> _showIfDue() async {
    if (!mounted || _showing || !_isForeground) return;
    if (!(ModalRoute.isCurrentOf(context) ?? true)) return;
    final entries = ref.read(unseenRejectedAttendancesProvider);
    if (entries.isEmpty) return;
    // Taken now: the page may be gone by the time "Mengerti" is tapped.
    final queue = ref.read(attendanceQueueControllerProvider.notifier);

    _showing = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => PopScope(
          canPop: false,
          child: AuraAlertDialog(
            tone: AuraDialogTone.error,
            icon: Icons.error_outline,
            title: rejectedAttendanceTitle,
            message: rejectedAttendanceMessage(entries),
            actions: [
              AuraDialogAction(
                label: rejectedAttendanceAcknowledge,
                onPressed: () {
                  // Marked read before the dialog closes, so it cannot open
                  // again for these on the way out.
                  unawaited(
                    queue.acknowledgeRejections([
                      for (final entry in entries) entry.clientEventId,
                    ]),
                  );
                  Navigator.of(dialogContext).pop();
                },
              ),
            ],
          ),
        ),
      );
    } finally {
      _showing = false;
    }
    // More may have come in meanwhile, or the dialog was taken away by a
    // navigation without being read: check again.
    if (mounted) _scheduleCheck();
  }

  @override
  Widget build(BuildContext context) {
    final unseen = ref.watch(unseenRejectedAttendancesProvider);
    // Registers this page for changes of whether it is the top route, so
    // coming back to it (a page or dialog above it closed) checks again.
    final isCurrent = ModalRoute.isCurrentOf(context) ?? true;
    if (unseen.isNotEmpty && isCurrent) _scheduleCheck();
    return widget.child;
  }
}
