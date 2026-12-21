import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/location/location_result.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/data/sync/attendance_sync_service.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_dashboard_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_locations_provider.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_queue_controller.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/automatic_time_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/current_location_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/current_location_state.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/trusted_attendance_date_provider.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/trusted_time_status_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/screens/attendance_presence_screen.dart';
import 'package:aura_mobile/shared/widgets/aura_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// The manual send on Presensi's pending-sync notice ("Coba lagi") reports each
// outcome in a snackbar coloured by the branch that chose its message; a
// rejection is told by the page's rejection dialog instead.

const _today = AttendanceTodayModel(
  date: '2026-07-20',
  isWorkingDay: true,
  workHours: WorkHoursModel(start: '08:00', end: '17:00'),
);

const _position = GeoPosition(
  latitude: -6.8516719,
  longitude: 107.5831051,
  accuracy: 5,
);

class _Dashboard extends AttendanceDashboardNotifier {
  @override
  Future<AttendanceDashboardModel> build() async =>
      const AttendanceDashboardModel(
        today: _today,
        summary: MonthlySummaryModel(month: '2026-07'),
      );
}

class _Location extends CurrentLocation {
  @override
  CurrentLocationState build() => const CurrentLocationState.success(_position);

  @override
  Future<void> fetch() async {}
}

class _AutomaticTime extends AutomaticTimeStatus {
  @override
  Future<bool?> build() async => true;
}

class _TrustedTime extends TrustedTimeStatus {
  @override
  Future<bool> build() async => true;
}

class _Offices extends AttendanceLocations {
  @override
  Future<List<AttendanceLocationModel>> build() async => const [];
}

/// One check-in waiting to be sent, last failing with [lastError]. The page
/// sends the queue itself when it opens; once [armed], a send ends in
/// [summary], or throws [failure] when given.
class _Queue extends AttendanceQueueController {
  _Queue({required this.summary, this.lastError, this.failure});

  final SyncSummary summary;
  final String? lastError;
  final Object? failure;
  var flushes = 0;
  var armed = false;

  AttendanceQueueEntry get _entry => AttendanceQueueEntry(
    clientEventId: 'event-1',
    type: AttendanceEventType.checkIn,
    workMode: 'wfh',
    capturedAt: '2026-07-20T08:00:00+07:00',
    lastError: lastError,
    createdAt: DateTime(2026, 7, 20, 8),
  );

  @override
  Future<List<AttendanceQueueEntry>> build() async => [_entry];

  @override
  Future<SyncSummary> flush() async {
    flushes++;
    if (!armed) {
      return const SyncSummary(synced: 0, rejected: 0, stillPending: 1);
    }
    if (failure case final failure?) throw failure;
    if (summary.rejected > 0) {
      // As the real queue reloads after a send the server refused.
      state = AsyncData([
        _entry.copyWith(
          status: QueuedEventStatus.rejected,
          lastError: _rejection,
        ),
      ]);
    }
    return summary;
  }

  @override
  Future<void> acknowledgeRejections(List<String> clientEventIds) async {
    state = AsyncData([
      for (final entry in state.requireValue)
        entry.copyWith(rejectionSeenAt: DateTime(2026, 7, 20, 9)),
    ]);
  }
}

const _rejection =
    'Hari ini Anda sedang dalam masa Izin yang telah disetujui, sehingga '
    'tidak dapat melakukan Check In.';

const _syncFailed =
    'Sinkronisasi belum berhasil. Periksa koneksi internet Anda, lalu coba '
    'lagi.';

Future<_Queue> _send(WidgetTester tester, _Queue queue) async {
  tester.view.physicalSize = const Size(393, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      attendanceDashboardProvider.overrideWith(_Dashboard.new),
      currentLocationProvider.overrideWith(_Location.new),
      automaticTimeStatusProvider.overrideWith(_AutomaticTime.new),
      trustedTimeStatusProvider.overrideWith(_TrustedTime.new),
      trustedAttendanceDateProvider.overrideWithValue(
        const AsyncData('2026-07-20'),
      ),
      attendanceQueueControllerProvider.overrideWith(() => queue),
      attendanceLocationsProvider.overrideWith(_Offices.new),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: AttendancePresenceScreen()),
    ),
  );
  // The live clock ticks every second, so pump explicitly instead of
  // settling.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  expect(find.text('Menunggu sinkronisasi'), findsOneWidget);
  // The page's own send on opening shows nothing.
  expect(find.byType(SnackBar), findsNothing);

  final opened = queue.flushes;
  queue.armed = true;
  await tester.tap(find.text('Coba lagi'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 500));
  expect(queue.flushes, opened + 1);
  return queue;
}

/// Opens Presensi, [width] wide at [textScale], with one capture waiting, and
/// leaves the pending banner on screen.
Future<void> _showBanner(
  WidgetTester tester, {
  required double width,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      attendanceDashboardProvider.overrideWith(_Dashboard.new),
      currentLocationProvider.overrideWith(_Location.new),
      automaticTimeStatusProvider.overrideWith(_AutomaticTime.new),
      trustedTimeStatusProvider.overrideWith(_TrustedTime.new),
      trustedAttendanceDateProvider.overrideWithValue(
        const AsyncData('2026-07-20'),
      ),
      attendanceQueueControllerProvider.overrideWith(
        () => _Queue(
          summary: const SyncSummary(synced: 0, rejected: 0, stillPending: 1),
        ),
      ),
      attendanceLocationsProvider.overrideWith(_Offices.new),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const AttendancePresenceScreen(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  // The maps plugin renders a text placeholder on fuchsia, so the real map
  // lays out without a platform view.
  final fuchsia = TargetPlatformVariant.only(TargetPlatform.fuchsia);

  testWidgets('everything sent: success', (tester) async {
    await _send(
      tester,
      _Queue(
        summary: const SyncSummary(synced: 1, rejected: 0, stillPending: 0),
      ),
    );
    expect(find.text('1 absensi berhasil dikirim.'), findsOneWidget);
    expect(
      find.widgetWithIcon(SnackBar, Icons.check_circle_outline_rounded),
      findsOneWidget,
    );
  }, variant: fuchsia);

  testWidgets(
    'the banner keeps its look; only the button reads "Coba lagi"',
    (tester) async {
      await _showBanner(tester, width: 393);

      expect(find.text('Menunggu sinkronisasi'), findsOneWidget);
      expect(find.text('Absensi tersimpan di perangkat.'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Coba lagi'), findsOneWidget);
      expect(find.text('Kirim'), findsNothing);
    },
    variant: fuchsia,
  );

  testWidgets(
    'where it fits, "Coba lagi" sits beside the text, as "Kirim" did',
    (tester) async {
      await _showBanner(tester, width: 768);

      final title = tester.getRect(find.text('Menunggu sinkronisasi'));
      final button = tester.getRect(
        find.widgetWithText(TextButton, 'Coba lagi'),
      );
      expect(button.left, greaterThan(title.right));
      expect(button.top, lessThan(title.bottom));
    },
    variant: fuchsia,
  );

  testWidgets(
    'with very large text on a narrow screen, "Coba lagi" goes below the '
    'text, so no word is broken',
    (tester) async {
      await _showBanner(tester, width: 320, textScale: 2);

      final body = tester.getRect(find.text('Absensi tersimpan di perangkat.'));
      final button = tester.getRect(
        find.widgetWithText(TextButton, 'Coba lagi'),
      );
      expect(button.top, greaterThanOrEqualTo(body.bottom));
      expect(tester.takeException(), isNull);
    },
    variant: fuchsia,
  );

  testWidgets('rejected by the server: told by the dialog, not a snackbar', (
    tester,
  ) async {
    await _send(
      tester,
      _Queue(
        summary: const SyncSummary(synced: 0, rejected: 1, stillPending: 0),
      ),
    );
    expect(find.byType(SnackBar), findsNothing);
    expect(
      find.text('Absensi ditolak server. Periksa detailnya.'),
      findsNothing,
    );
    expect(find.byType(AuraAlertDialog), findsOneWidget);
    expect(find.text('Absensi Tidak Tercatat'), findsOneWidget);
    expect(find.textContaining('Alasan: $_rejection'), findsOneWidget);

    await tester.tap(find.text('Mengerti'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(AuraAlertDialog), findsNothing);
  }, variant: fuchsia);

  testWidgets('still waiting, no reason recorded: error', (tester) async {
    await _send(
      tester,
      _Queue(
        summary: const SyncSummary(synced: 0, rejected: 0, stillPending: 1),
      ),
    );
    expect(find.text(_syncFailed), findsOneWidget);
    expect(
      find.widgetWithIcon(SnackBar, Icons.error_outline_rounded),
      findsOneWidget,
    );
  }, variant: fuchsia);

  testWidgets('still waiting, with the recorded reason: error', (tester) async {
    await _send(
      tester,
      _Queue(
        summary: const SyncSummary(synced: 0, rejected: 0, stillPending: 1),
        lastError: networkErrorMessage,
      ),
    );
    expect(find.text(_syncFailed), findsOne);
    expect(find.textContaining(networkErrorMessage), findsNothing);
    expect(
      find.widgetWithIcon(SnackBar, Icons.error_outline_rounded),
      findsOneWidget,
    );
  }, variant: fuchsia);

  testWidgets('nothing to send: information', (tester) async {
    await _send(
      tester,
      _Queue(
        summary: const SyncSummary(synced: 0, rejected: 0, stillPending: 0),
      ),
    );
    expect(find.text('Tidak ada absensi untuk dikirim.'), findsOneWidget);
    expect(
      find.widgetWithIcon(SnackBar, Icons.info_outline_rounded),
      findsOneWidget,
    );
  }, variant: fuchsia);

  testWidgets('the send itself fails: error', (tester) async {
    await _send(
      tester,
      _Queue(
        summary: const SyncSummary(synced: 0, rejected: 0, stillPending: 1),
        failure: StateError('queue unavailable'),
      ),
    );
    expect(find.text(_syncFailed), findsOneWidget);
    expect(find.textContaining('queue unavailable'), findsNothing);
    expect(
      find.widgetWithIcon(SnackBar, Icons.error_outline_rounded),
      findsOneWidget,
    );
  }, variant: fuchsia);
}
