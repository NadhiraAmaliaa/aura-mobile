import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/device/device_time_providers.dart';
import '../../../../core/device/device_time_settings.dart';
import '../../../../core/device/trusted_time_service.dart';
import '../../../../core/location/location_result.dart';
import '../../../../shared/theme/system_bars.dart';
import '../../../../shared/widgets/aura_dialog.dart';
import '../../../../shared/widgets/aura_form.dart';
import '../../../../shared/widgets/aura_notice.dart';
import '../../../../shared/widgets/aura_snack_bar.dart';
import '../../../late_arrival/presentation/widgets/late_arrival_lock_notice.dart';
import '../../data/local/attendance_queue_entry.dart';
import '../../data/models/attendance_models.dart';
import '../attendance_day.dart';
import '../geofence_evaluation.dart';
import '../providers/attendance_dashboard_notifier.dart';
import '../providers/attendance_locations_provider.dart';
import '../providers/attendance_queue_controller.dart';
import '../providers/automatic_time_notifier.dart';
import '../providers/current_location_notifier.dart';
import '../providers/current_location_state.dart';
import '../providers/trusted_attendance_date_provider.dart';
import '../providers/trusted_time_status_notifier.dart';
import '../widgets/attendance_action_buttons.dart';
import '../widgets/attendance_block_dialogs.dart';
import '../widgets/attendance_map.dart';
import '../widgets/rejected_attendance_notice.dart';
import '../widgets/today_history_table.dart';

/// Work mode that requires on-site (office radius) validation.
const _workModeWfo = 'wfo';

/// The attendance action currently in progress (acquiring a fix / submitting).
enum _PendingAction { checkIn, checkOut }

/// Selectable attendance types shown in the "JENIS ABSENSI" sheet.
const _attendanceTypes =
    <({String value, String label, String hint, IconData icon})>[
      (
        value: _workModeWfo,
        label: 'WFO',
        hint: 'Bekerja dari kantor',
        icon: Icons.apartment_outlined,
      ),
      (
        value: 'wfh',
        label: 'WFH',
        hint: 'Bekerja dari rumah',
        icon: Icons.home_outlined,
      ),
      (
        value: 'dinas',
        label: 'Dinas',
        hint: 'Dinas luar / tugas lapangan',
        icon: Icons.business_center_outlined,
      ),
    ];

// Presensi palette. Heading and page background are the AURA tokens used on
// Home, Dashboard and History; the date card colours come from the approved
// Presensi reference design. Kept local until a shared AURA palette exists.
// There is deliberately no Theme override: the map overlays read the app
// theme and must render as before.
const _heading = Color(0xFF123F69);
const _pageGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFFE5EFFB), Color(0xFFF5F8F8)],
  stops: [0, 0.7],
);
const _dateCardBackground = Color(0xFFD9EEE3);
const _dateIconBackground = Color(0xFFF1F8F0);
const _dateIconGreen = Color(0xFF5ABF5F);

/// Dedicated attendance (presensi) page reached from the summary page's
/// "Presensi Magang" button.
///
/// Hosts the live map, the current date/time, today's attendance history and
/// the Check In / Check Out actions. The device location is refreshed on open
/// so any attendance action starts from a fresh fix. All submission flows
/// through the existing check-in / check-out controllers — this screen is a
/// UI/navigation shell only and does not change any business rules.
class AttendancePresenceScreen extends ConsumerStatefulWidget {
  const AttendancePresenceScreen({super.key});

  @override
  ConsumerState<AttendancePresenceScreen> createState() =>
      _AttendancePresenceScreenState();
}

class _AttendancePresenceScreenState
    extends ConsumerState<AttendancePresenceScreen>
    with WidgetsBindingObserver {
  static const double _mapSectionHeight = 260;

  /// Which action is currently acquiring a fresh fix / submitting, so the
  /// pressed button shows progress and both buttons stay disabled meanwhile.
  _PendingAction? _pendingAction;

  /// Guards [_promptAutoTimeBlocked] so the hard-block dialog is shown one at a
  /// time — first detection, resume re-check and capture attempts never stack.
  bool _autoTimeDialogOpen = false;

  /// Guards [_promptMockLocationBlocked] so the dialog is shown one at a time.
  bool _mockLocationDialogOpen = false;

  /// Guards [_promptTrustedTimeBlocked] so the dialog is shown one at a time.
  bool _trustedTimeDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Refresh the current location every time the page opens, before any
    // attendance action, so submissions use a fresh fix. Also drain any events
    // left pending from a previous session.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(currentLocationProvider.notifier).fetch();
      ref.read(attendanceQueueControllerProvider.notifier).flush();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When the app returns to the foreground (e.g. after the user enabled GPS
    // from the settings screen, or handled the system dialog), automatically
    // re-attempt a fresh fix so attendance state continues without a manual
    // retry. Only re-fetch when we don't already have a usable fix so a normal
    // resume never re-prompts once location is on.
    if (state != AppLifecycleState.resumed) return;
    final locationState = ref.read(currentLocationProvider);
    if (locationState is LocationError || locationState is LocationIdle) {
      ref.read(currentLocationProvider.notifier).fetch();
    }
    // Re-check the device automatic-clock setting so the block clears itself
    // once the user enables it from the Date & Time settings screen.
    ref.read(automaticTimeStatusProvider.notifier).refresh();
    // Re-check trusted time: reconnecting refreshes the anchor via the HTTP
    // interceptor, so the block clears itself once the device is back online.
    ref.read(trustedTimeStatusProvider.notifier).refresh();
  }

  void _showSnack(String message, {required AuraSnackTone tone}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(auraSnackBar(message, tone: tone));
  }

  /// Surfaces a blocking business-rule failure (duplicate check-in, check-out
  /// before check-in, geofence / mock-location rejection, automatic-clock
  /// block) as a modal dialog the user must acknowledge. Success, queued-offline
  /// and sync progress stay as lightweight snackbars.
  Future<void> _showAlert(
    String message, {
    String title = 'Tidak dapat melakukan absensi',
  }) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AuraAlertDialog(
        tone: AuraDialogTone.error,
        icon: Icons.error_outline,
        title: title,
        message: message,
        actions: [
          AuraDialogAction(
            label: 'Mengerti',
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ],
      ),
    );
  }

  Future<void> _onCheckInPressed() async {
    // Tapping outside or Back closes it with no type, as the sheet did.
    final type = await showDialog<String>(
      context: context,
      builder: (_) => const _AttendanceTypeDialog(),
    );
    if (type == null || !mounted) return;

    setState(() => _pendingAction = _PendingAction.checkIn);
    try {
      // Always submit against a fresh fix rather than the one captured on open.
      final position = await ref
          .read(currentLocationProvider.notifier)
          .acquireFresh();
      if (!mounted) return;

      // Reject spoofed/mocked GPS for every work mode before submitting.
      if (!_ensureLocationTrusted()) return;

      // WFO must be inside an office radius; WFH skips validation; Dinas defers
      // to the server's business rules. For WFO we also freeze the matched
      // office as the geofence snapshot sent to the backend.
      AttendanceLocationModel? office;
      if (type == _workModeWfo) {
        office = await _resolveOfficeForWfo(position);
        if (office == null) return;
      }

      final entry = await ref
          .read(attendanceQueueControllerProvider.notifier)
          .capture(
            type: AttendanceEventType.checkIn,
            workMode: type,
            latitude: position?.latitude,
            longitude: position?.longitude,
            office: office,
            today: _todaySnapshot(),
          );
      if (!mounted) return;
      _showCaptureOutcome(entry, syncedMessage: 'Check In berhasil.');
    } on AutomaticTimeDisabledException {
      if (!mounted) return;
      _handleAutomaticTimeBlocked();
    } on TrustedTimeUnavailableException {
      if (!mounted) return;
      _handleTrustedTimeBlocked();
    } on AttendanceRuleException catch (error) {
      // A deterministic business rule (duplicate, past cutoff, outside radius)
      // blocked the capture before it was queued: show it as the block dialog.
      if (!mounted) return;
      _showAlert(error.message);
    } catch (error) {
      // Never let a capture fail silently: any other error (fresh-fix failure,
      // office lookup / cache read, queue write, unexpected server response)
      // must still reach the user as a dialog instead of just resetting the
      // button with no feedback.
      if (!mounted) return;
      _showAlert('Absensi gagal diproses. Silakan coba lagi.');
    } finally {
      if (mounted) setState(() => _pendingAction = null);
    }
  }

  /// Surfaces the automatic-clock hard block from a capture attempt: refreshes
  /// the status notifier (disables the buttons) then shows the block dialog.
  void _handleAutomaticTimeBlocked() {
    ref.read(automaticTimeStatusProvider.notifier).refresh();
    unawaited(_promptAutoTimeBlocked());
  }

  /// Surfaces the trusted-time block from a capture attempt: refreshes the
  /// status notifier (disables the buttons) then shows the block dialog.
  void _handleTrustedTimeBlocked() {
    ref.read(trustedTimeStatusProvider.notifier).refresh();
    unawaited(_promptTrustedTimeBlocked());
  }

  /// Shows the trusted-time hard block while no valid time anchor exists (fresh
  /// install, or the anchor was invalidated by a device reboot). Reuses the
  /// AGHRIS-style non-dismissible dialog: the user must acknowledge, after which
  /// they are sent back to the attendance dashboard. Reconnecting re-establishes
  /// the anchor via the HTTP interceptor and clears the block. Only one dialog
  /// is ever shown at a time so repeated detections never stack.
  Future<void> _promptTrustedTimeBlocked() async {
    if (_trustedTimeDialogOpen || !mounted) return;
    _trustedTimeDialogOpen = true;
    await showTrustedTimeBlockedDialog(context);
    _trustedTimeDialogOpen = false;
    if (!mounted) return;
    // Never let the user linger on the capture page without verified time.
    if (context.canPop()) context.pop();
  }

  /// Shows the AGHRIS-style hard block while the device clock is manual. The
  /// dialog cannot be dismissed by tapping outside or the system back button,
  /// so the user must choose: open the system Date & Time settings, or leave
  /// the attendance page (OK). Only one dialog is ever shown at a time, so
  /// repeated detections (first open, resume re-check, capture attempt) never
  /// stack or loop.
  Future<void> _promptAutoTimeBlocked() async {
    if (_autoTimeDialogOpen || !mounted) return;
    _autoTimeDialogOpen = true;
    final choice = await showAutoTimeBlockedDialog(context);
    _autoTimeDialogOpen = false;
    if (!mounted) return;
    switch (choice) {
      case AutoTimeBlockedChoice.openSettings:
        // Reuse the existing shortcut; the resume re-check clears the block or
        // re-prompts if the user comes back with it still disabled.
        await ref.read(deviceTimeSettingsProvider).openDateTimeSettings();
      case AutoTimeBlockedChoice.dismissed:
        // Never let the user linger on the capture page while the clock is
        // still manual — send them back to the attendance dashboard.
        if (context.canPop()) context.pop();
    }
  }

  /// Shows the mock-location hard block when a mocked fix is detected. Mirrors
  /// the trusted-time block: the non-dismissible dialog must be acknowledged,
  /// after which the user is sent back to the previous screen. The buttons stay
  /// disabled until a non-mocked fix succeeds. Only one dialog is ever shown at
  /// a time so repeated detections never stack.
  Future<void> _promptMockLocationBlocked() async {
    if (_mockLocationDialogOpen || !mounted) return;
    _mockLocationDialogOpen = true;
    await showMockLocationBlockedDialog(context);
    _mockLocationDialogOpen = false;
    if (!mounted) return;
    // Never let the user linger on the capture page with a mocked location.
    if (context.canPop()) context.pop();
  }

  /// Guards every work mode against a spoofed/mocked GPS fix. The location
  /// service rejects a mocked fix as a [LocationFailureKind.mocked] failure;
  /// this surfaces that reason and blocks submission. Returns `true` when the
  /// fix is trusted (or the failure was unrelated to mocking).
  bool _ensureLocationTrusted() {
    final state = ref.read(currentLocationProvider);
    if (state is LocationError && state.kind == LocationFailureKind.mocked) {
      _showAlert(state.message);
      return false;
    }
    return true;
  }

  /// Today's server-backed snapshot (attendance, work hours, working-day flag),
  /// passed to [AttendanceQueueController.capture] so it can locally enforce the
  /// duplicate / cutoff / ordering rules against the same data the backend uses.
  /// `null` when the dashboard has not resolved (offline with no cache).
  AttendanceTodayModel? _todaySnapshot() {
    return switch (ref.read(attendanceDashboardProvider)) {
      AsyncData(:final value) => value.today,
      _ => null,
    };
  }

  /// Whether today's check-in has been recorded — from the server-backed
  /// dashboard or a still-pending offline capture. Gates a check-out so it is
  /// never captured out of order (mirrors the backend ordering rule, but also
  /// holds offline where the server can't reject it).
  bool _hasCheckedInToday() {
    final today = switch (ref.read(attendanceDashboardProvider)) {
      AsyncData(:final value) => value.today,
      _ => null,
    };
    final attendance = _currentDayAttendance(
      today,
      ref.read(trustedAttendanceDateProvider).value,
    );
    final serverCheckedIn = attendance?.checkInTime != null;
    return serverCheckedIn ||
        ref.read(pendingAttendanceActionsProvider).hasCheckIn;
  }

  /// Resolves the office a WFO action is standing in, mirroring the check-in
  /// policy. Uses the live office list when available, otherwise the on-device
  /// cache (so it still works offline). Returns the matched office, or `null`
  /// after showing a snackbar when the action may not proceed.
  Future<AttendanceLocationModel?> _resolveOfficeForWfo(
    GeoPosition? position,
  ) async {
    if (position == null) {
      _showSnack(
        'Ambil lokasi Anda terlebih dahulu.',
        tone: AuraSnackTone.warning,
      );
      return null;
    }
    final offices = await ref.read(geofenceOfficesProvider.future);
    if (!mounted) return null;

    final verdict = evaluateGeofence(
      offices,
      position.latitude,
      position.longitude,
    );
    if (verdict is GeofenceInside) return verdict.location;

    _showAlert(switch (verdict) {
      GeofenceOutside(:final location, :final distanceMeters) =>
        'Anda di luar radius kantor ${location.name} '
            '(${distanceMeters.round()} m).',
      GeofenceNoLocations() =>
        'Lokasi presensi belum tersedia\n'
            'Silakan hubungi administrator untuk mengonfigurasi lokasi presensi',
      _ => 'Lokasi tidak valid untuk WFO.',
    });
    return null;
  }

  /// Turns a captured queue entry into user feedback: a lightweight snackbar
  /// for success or an offline-queued capture. A server rejection is told by
  /// the page's [RejectedAttendanceNotice], the same dialog as for a rejection
  /// found by a later sync, so it is never announced twice.
  void _showCaptureOutcome(
    AttendanceQueueEntry entry, {
    required String syncedMessage,
  }) {
    switch (entry.status) {
      case QueuedEventStatus.synced:
        _showSnack(syncedMessage, tone: AuraSnackTone.success);
      case QueuedEventStatus.pending:
        _showSnack(
          'Absensi tersimpan. Akan dikirim otomatis saat online.',
          tone: AuraSnackTone.pending,
        );
      case QueuedEventStatus.rejected:
        break;
    }
  }

  Future<void> _onCheckOutPressed(String? workMode) async {
    // A check-out is only valid after today's check-in. The backend enforces
    // this too, but offline there is no server to reject it — without this
    // guard an out-of-order check-out would be silently queued and only fail
    // later at sync. Blocks the capture entirely, online or offline.
    if (!_hasCheckedInToday()) {
      _showAlert('Anda harus Check In terlebih dahulu sebelum Check Out.');
      return;
    }
    setState(() => _pendingAction = _PendingAction.checkOut);
    try {
      // Always submit against a fresh fix rather than the one captured on open.
      final position = await ref
          .read(currentLocationProvider.notifier)
          .acquireFresh();
      if (!mounted) return;

      // Reject spoofed/mocked GPS for every work mode before submitting.
      if (!_ensureLocationTrusted()) return;

      // The work mode was fixed at check-in; only WFO is validated on-site.
      AttendanceLocationModel? office;
      if (workMode == _workModeWfo) {
        office = await _resolveOfficeForWfo(position);
        if (office == null) return;
      }

      final entry = await ref
          .read(attendanceQueueControllerProvider.notifier)
          .capture(
            type: AttendanceEventType.checkOut,
            latitude: position?.latitude,
            longitude: position?.longitude,
            office: office,
            today: _todaySnapshot(),
          );
      if (!mounted) return;
      _showCaptureOutcome(entry, syncedMessage: 'Check Out berhasil.');
    } on AutomaticTimeDisabledException {
      if (!mounted) return;
      _handleAutomaticTimeBlocked();
    } on TrustedTimeUnavailableException {
      if (!mounted) return;
      _handleTrustedTimeBlocked();
    } on AttendanceRuleException catch (error) {
      // A deterministic business rule (missing check-in, out-of-order,
      // outside radius) blocked the capture before it was queued.
      if (!mounted) return;
      _showAlert(error.message);
    } catch (error) {
      // Never let a capture fail silently: surface any other error as a dialog
      // instead of just resetting the button with no feedback.
      if (!mounted) return;
      _showAlert('Absensi gagal diproses. Silakan coba lagi.');
    } finally {
      if (mounted) setState(() => _pendingAction = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locationState = ref.watch(currentLocationProvider);
    final dashboard = ref.watch(attendanceDashboardProvider);
    // `false` = device clock is manual; block attendance. `null`/`true` allow.
    final autoTimeBlocked =
        ref.watch(automaticTimeStatusProvider).value == false;
    // Trusted-time gate. `true` = a valid anchor exists for this boot session;
    // `null` (loading) = a verification attempt is still in flight — disable the
    // buttons without a dialog; `false` = verified unavailable — block + dialog.
    final trustedTimeStatus = ref.watch(trustedTimeStatusProvider);
    final trustedTimeReady = trustedTimeStatus.value == true;

    // Hard block: whenever the clock resolves to manual (first load or a resume
    // re-check), surface the AGHRIS-style block dialog. The prompt is guarded
    // so it never stacks or loops.
    ref.listen<AsyncValue<bool?>>(automaticTimeStatusProvider, (_, next) {
      if (next.value == false) unawaited(_promptAutoTimeBlocked());
    });

    // Trusted-time block: whenever no valid anchor exists (first load or a
    // resume re-check), surface the block dialog. The prompt is guarded so it
    // never stacks or loops.
    ref.listen<AsyncValue<bool>>(trustedTimeStatusProvider, (_, next) {
      if (next.value == false) unawaited(_promptTrustedTimeBlocked());
    });

    // Mock-location hard block: whenever a location fetch returns a mocked fix,
    // surface the blocking dialog and disable the attendance buttons — mirrors
    // the automatic-time pattern.
    final mockLocationBlocked = switch (locationState) {
      LocationError(:final kind) => kind == LocationFailureKind.mocked,
      _ => false,
    };

    ref.listen<CurrentLocationState>(currentLocationProvider, (_, next) {
      if (next is LocationError && next.kind == LocationFailureKind.mocked) {
        unawaited(_promptMockLocationBlocked());
      }
    });

    final position = switch (locationState) {
      LocationReady(:final position) => position,
      _ => null,
    };

    final today = switch (dashboard) {
      AsyncData(:final value) => value.today,
      _ => null,
    };
    // A snapshot cached on an earlier day is not today's record: it neither
    // fills today's history nor fixes the check-out work mode.
    final attendance = _currentDayAttendance(
      today,
      ref.watch(trustedAttendanceDateProvider).value,
    );

    // Fold in today's queued (offline) actions so the screen reflects a capture
    // immediately — before it has synced to the server-backed dashboard.
    final pendingActions = ref.watch(pendingAttendanceActionsProvider);
    // Work mode to gate an offline WFO check-out: the server record if present,
    // otherwise the queued check-in's mode.
    final checkOutWorkMode =
        attendance?.workMode ?? pendingActions.checkInWorkMode;

    final isCheckingIn = _pendingAction == _PendingAction.checkIn;
    final isCheckingOut = _pendingAction == _PendingAction.checkOut;
    final isBusy = isCheckingIn || isCheckingOut;

    // Buttons are gated by technical constraints — an in-flight capture, the
    // automatic-clock hard block, and mock-location detection. Business rules
    // (already checked in, leave, check-out ordering) are decided by the
    // backend, which returns a friendly message shown as a dialog.
    final canCheckIn =
        !isBusy && !autoTimeBlocked && trustedTimeReady && !mockLocationBlocked;
    final canCheckOut =
        !isBusy && !autoTimeBlocked && trustedTimeReady && !mockLocationBlocked;

    // Same page background and transparent AppBar as Home, Dashboard and
    // History. Only the page is painted — no Theme override — so the map and
    // the coordinates card render exactly as before.
    final page = DecoratedBox(
      decoration: const BoxDecoration(gradient: _pageGradient),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Presensi'),
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          foregroundColor: _heading,
          titleTextStyle: const TextStyle(
            color: _heading,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
          systemOverlayStyle: auraSystemBars,
        ),
        body: Column(
          children: [
            SizedBox(
              height: _mapSectionHeight,
              width: double.infinity,
              child: CheckInMap(userPosition: position),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  const _LiveDateTimeCard(),
                  const _PendingSyncNotice(),
                  if (locationState is LocationError) ...[
                    const SizedBox(height: 12),
                    _LocationErrorNotice(
                      error: locationState,
                      onRetry: () =>
                          ref.read(currentLocationProvider.notifier).fetch(),
                      onOpenLocationSettings: () => ref
                          .read(currentLocationProvider.notifier)
                          .openLocationSettings(),
                      onOpenAppSettings: () => ref
                          .read(currentLocationProvider.notifier)
                          .openAppSettings(),
                    ),
                  ],
                  // Development aid only: debug builds show the raw fix;
                  // release and profile builds omit the card and its spacing.
                  if (kDebugMode) ...[
                    const SizedBox(height: 12),
                    _CoordinatesCard(
                      position: position,
                      loading: locationState is LocationLoading,
                      onRefresh: () =>
                          ref.read(currentLocationProvider.notifier).fetch(),
                    ),
                  ],
                  // Today's Izin Datang Terlambat lock, right above the
                  // buttons it affects; nothing otherwise.
                  LateArrivalLockNotice(today: today),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: CheckInButton(
                          busy: isCheckingIn,
                          onPressed: canCheckIn ? _onCheckInPressed : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CheckOutButton(
                          busy: isCheckingOut,
                          onPressed: canCheckOut
                              ? () => _onCheckOutPressed(checkOutWorkMode)
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const TodayHistoryTitle(),
                  const SizedBox(height: 12),
                  TodayHistoryTable(
                    attendance: attendance,
                    loading: dashboard is AsyncLoading,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    // Tells about any capture the server rejected — an offline one synced
    // later, or one sent right away — over Presensi.
    return RejectedAttendanceNotice(child: page);
  }
}

/// A centred dialog that asks which type of attendance to record: one card per
/// type, WFO chosen to start with. "Absen" closes it with the chosen type;
/// tapping outside or Back closes it with none.
class _AttendanceTypeDialog extends StatefulWidget {
  const _AttendanceTypeDialog();

  @override
  State<_AttendanceTypeDialog> createState() => _AttendanceTypeDialogState();
}

class _AttendanceTypeDialogState extends State<_AttendanceTypeDialog> {
  String _selected = _attendanceTypes.first.value;

  static const _blueTint = Color(0xFFE3EEFF);
  static const _blue = Color(0xFF3D72C9);

  // Zero letter spacing overrides the inherited M3 tracking, as on the AURA
  // pages; styled on the Text so it keeps the theme's font family.
  static const _titleStyle = TextStyle(
    color: AuraForm.heading,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    height: 1.3,
    letterSpacing: 0.4,
  );
  static const _labelStyle = TextStyle(
    color: AuraForm.heading,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    height: 1.3,
    letterSpacing: 0,
  );
  static const _hintStyle = TextStyle(
    color: AuraForm.bodyMuted,
    fontSize: 13,
    height: 1.35,
    letterSpacing: 0,
  );

  static final _radioFill = WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.selected)
        ? AuraForm.navy
        : AuraForm.bodyMuted,
  );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
      // On small screens or with large text the title and cards scroll and
      // "Absen" stays in view.
      scrollable: true,
      titlePadding: EdgeInsets.zero,
      contentPadding: EdgeInsets.zero,
      actionsPadding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      title: const Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 4),
        child: Text(
          'JENIS ABSENSI',
          textAlign: TextAlign.center,
          style: _titleStyle,
        ),
      ),
      content: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: RadioGroup<String>(
          groupValue: _selected,
          onChanged: (value) {
            if (value != null) setState(() => _selected = value);
          },
          child: Column(
            children: [
              for (var i = 0; i < _attendanceTypes.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _typeCard(_attendanceTypes[i]),
              ],
            ],
          ),
        ),
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(_selected),
            style: FilledButton.styleFrom(
              backgroundColor: AuraForm.navy,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(14)),
              ),
            ),
            icon: const Icon(Icons.arrow_forward, size: 20),
            label: const Text(
              'Absen',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: 0,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// A tappable card for [type]: its icon tile, label and hint, and its radio.
  /// The chosen card is outlined in navy on a light blue fill.
  Widget _typeCard(
    ({String value, String label, String hint, IconData icon}) type,
  ) {
    final selected = type.value == _selected;
    return Material(
      color: selected ? _blueTint : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        side: BorderSide(
          color: selected ? AuraForm.navy : AuraForm.fieldBorder,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _selected = type.value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 40,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: selected ? AuraForm.navy : _blueTint,
                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                  ),
                  child: Icon(
                    type.icon,
                    size: 22,
                    color: selected ? Colors.white : _blue,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(type.label, style: _labelStyle),
                    Text(type.hint, style: _hintStyle),
                  ],
                ),
              ),
              Radio<String>(value: type.value, fillColor: _radioFill),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows an inline notice when attendance events are queued but not yet synced,
/// with a manual retry. Renders nothing when the queue is drained.
class _PendingSyncNotice extends ConsumerStatefulWidget {
  const _PendingSyncNotice();

  @override
  ConsumerState<_PendingSyncNotice> createState() => _PendingSyncNoticeState();
}

class _PendingSyncNoticeState extends ConsumerState<_PendingSyncNotice> {
  bool _flushing = false;

  Future<void> _flush() async {
    if (_flushing) return;
    setState(() => _flushing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final summary = await ref
          .read(attendanceQueueControllerProvider.notifier)
          .flush();
      if (!mounted) return;

      final String message;
      final AuraSnackTone tone;
      if (summary.synced > 0 && summary.stillPending == 0) {
        message = '${summary.synced} absensi berhasil dikirim.';
        tone = AuraSnackTone.success;
      } else if (summary.rejected > 0 && summary.stillPending == 0) {
        // Told, with its reason, by the page's rejection dialog: no second
        // message for it.
        return;
      } else if (summary.stillPending > 0) {
        message = _syncFailedMessage;
        tone = AuraSnackTone.error;
      } else {
        message = 'Tidak ada absensi untuk dikirim.';
        tone = AuraSnackTone.info;
      }
      messenger.showSnackBar(auraSnackBar(message, tone: tone));
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        auraSnackBar(_syncFailedMessage, tone: AuraSnackTone.error),
      );
    } finally {
      if (mounted) setState(() => _flushing = false);
    }
  }

  /// Shown when a manual retry leaves absences still waiting; the queued
  /// entries are kept and sent later.
  static const _syncFailedMessage =
      'Sinkronisasi belum berhasil. Periksa koneksi internet Anda, lalu coba '
      'lagi.';

  static const _colors = AuraNotice.warning;
  static const _title = 'Menunggu sinkronisasi';
  static const _body = 'Absensi tersimpan di perangkat.';
  static const _retry = 'Coba lagi';
  static const _iconSize = 20.0;
  static const _iconGap = 12.0;

  /// Whether every word of the text still fits beside the "Coba lagi" button
  /// in [width], the room inside the card. Only very large text on a narrow
  /// screen does not; the button then goes below the text, so no word is
  /// broken.
  bool _retryFitsBeside(BuildContext context, double width) {
    final button =
        AuraForm.textSize(context, _retry, AuraNotice.actionLabel).width + 24;
    final room = width - _iconSize - _iconGap - (button < 48 ? 48 : button);
    bool fits(String text, TextStyle style) => text
        .split(' ')
        .every((word) => AuraForm.textSize(context, word, style).width <= room);
    return fits(_title, AuraNotice.title(_colors)) &&
        fits(_body, AuraNotice.body(_colors));
  }

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(pendingAttendanceCountProvider);
    if (pending == 0) return const SizedBox.shrink();

    const colors = _colors;
    final message = Row(
      children: [
        Icon(Icons.cloud_upload_outlined, size: _iconSize, color: colors.ink),
        const SizedBox(width: _iconGap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_title, style: AuraNotice.title(colors)),
              Text(_body, style: AuraNotice.body(colors)),
            ],
          ),
        ),
      ],
    );
    final retry = TextButton(
      onPressed: _flushing ? null : _flush,
      style: AuraNotice.action(colors),
      child: _flushing
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.ink,
              ),
            )
          : const Text(_retry, style: AuraNotice.actionLabel),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        decoration: AuraNotice.card(colors),
        child: LayoutBuilder(
          builder: (context, constraints) =>
              _retryFitsBeside(context, constraints.maxWidth)
              ? Row(
                  children: [
                    Expanded(child: message),
                    retry,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: message,
                    ),
                    Align(alignment: Alignment.centerRight, child: retry),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Soft mint card (from the Presensi reference) that shows the current date
/// and time, ticking every second.
class _LiveDateTimeCard extends StatefulWidget {
  const _LiveDateTimeCard();

  @override
  State<_LiveDateTimeCard> createState() => _LiveDateTimeCardState();
}

class _LiveDateTimeCardState extends State<_LiveDateTimeCard> {
  late final Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: _dateCardBackground,
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
      child: Padding(
        // 7 + 40dp circle + 7 = 54dp at normal text size (was 68dp).
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                color: _dateIconBackground,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: EdgeInsets.all(10),
                child: Icon(
                  Icons.calendar_month_rounded,
                  size: 20,
                  color: _dateIconGreen,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _formatIndoDateTime(_now),
                style: const TextStyle(
                  color: _heading,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  // Fixed-width digits so the ticking seconds don't jitter.
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Formats [dt] as e.g. "Rabu 8 Juli 2026, 15:43:01" (Indonesian).
String _formatIndoDateTime(DateTime dt) {
  const days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  final day = days[dt.weekday - 1];
  final month = months[dt.month - 1];
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  final ss = dt.second.toString().padLeft(2, '0');
  return '$day ${dt.day} $month ${dt.year}, $hh:$mm:$ss';
}

/// Verification read-out of the current GPS coordinates and accuracy.
///
/// Surfaces the raw latitude/longitude (and the reported horizontal accuracy)
/// so the fix can be eyeballed against the office location before checking in.
class _CoordinatesCard extends StatelessWidget {
  const _CoordinatesCard({
    required this.position,
    required this.loading,
    required this.onRefresh,
  });

  final GeoPosition? position;
  final bool loading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pos = position;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.my_location, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Koordinat Anda',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                if (loading && pos == null)
                  Text('Mengambil lokasi…', style: theme.textTheme.bodySmall)
                else if (pos == null)
                  Text(
                    'Lokasi belum tersedia',
                    style: theme.textTheme.bodySmall,
                  )
                else ...[
                  Text(
                    '${pos.latitude.toStringAsFixed(7)}, '
                    '${pos.longitude.toStringAsFixed(7)}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (pos.accuracy != null)
                    Text(
                      'Akurasi ±${pos.accuracy!.toStringAsFixed(0)} m',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ],
            ),
          ),
          IconButton(
            onPressed: loading ? null : onRefresh,
            icon: loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            tooltip: 'Perbarui lokasi',
          ),
        ],
      ),
    );
  }
}

class _LocationErrorNotice extends StatelessWidget {
  const _LocationErrorNotice({
    required this.error,
    required this.onRetry,
    required this.onOpenLocationSettings,
    required this.onOpenAppSettings,
  });
  final LocationError error;

  /// Re-run the location flow. For a disabled service this re-triggers the
  /// in-app system dialog (the primary path); for a transient error it simply
  /// retries the fix.
  final VoidCallback onRetry;

  /// Open the OS location-services screen — the fallback when the in-app
  /// resolution dialog is unavailable on the device.
  final VoidCallback onOpenLocationSettings;

  /// Open the app's settings page (for a permanently denied permission).
  final VoidCallback onOpenAppSettings;

  @override
  Widget build(BuildContext context) {
    final serviceDisabled = error.kind == LocationFailureKind.serviceDisabled;
    final deniedForever =
        error.kind == LocationFailureKind.permissionDeniedForever;
    final mocked = error.kind == LocationFailureKind.mocked;
    // Amber when the user can fix a setting, red for a failure or a mocked
    // location.
    final colors = switch (error.kind) {
      LocationFailureKind.serviceDisabled ||
      LocationFailureKind.permissionDenied ||
      LocationFailureKind.permissionDeniedForever => AuraNotice.warning,
      _ => AuraNotice.error,
    };
    final action = AuraNotice.action(colors);
    const label = AuraNotice.actionLabel;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 4),
      decoration: AuraNotice.card(colors),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  mocked ? Icons.gps_off : Icons.location_off,
                  size: 20,
                  color: colors.ink,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(error.message, style: AuraNotice.body(colors)),
                ),
              ],
            ),
          ),
          if (mocked)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 32, right: 6),
              child: Text(
                'Check In dan Check Out dinonaktifkan selama lokasi '
                'tidak dapat diverifikasi.',
                style: AuraNotice.body(colors).copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (serviceDisabled) ...[
                TextButton(
                  onPressed: onOpenLocationSettings,
                  style: action,
                  child: const Text('Buka Pengaturan', style: label),
                ),
                TextButton(
                  onPressed: onRetry,
                  style: action,
                  child: const Text('Aktifkan GPS', style: label),
                ),
              ] else if (deniedForever)
                TextButton(
                  onPressed: onOpenAppSettings,
                  style: action,
                  child: const Text('Buka Pengaturan', style: label),
                )
              else
                TextButton(
                  onPressed: onRetry,
                  style: action,
                  child: const Text('Coba lagi', style: label),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// [today]'s attendance record when the snapshot belongs to the trusted
/// [currentDate] (or that date is unknown); `null` for a snapshot cached on
/// another day.
AttendanceModel? _currentDayAttendance(
  AttendanceTodayModel? today,
  String? currentDate,
) {
  if (today == null || isOtherAttendanceDay(today.date, currentDate)) {
    return null;
  }
  return today.attendance;
}
