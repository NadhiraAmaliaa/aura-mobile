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
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// The manual send on Presensi's pending-sync notice ("Kirim") reports each
// outcome in a snackbar coloured by the branch that chose its message.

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

  @override
  Future<List<AttendanceQueueEntry>> build() async => [
    AttendanceQueueEntry(
      clientEventId: 'event-1',
      type: AttendanceEventType.checkIn,
      workMode: 'wfh',
      capturedAt: '2026-07-20T08:00:00+07:00',
      lastError: lastError,
      createdAt: DateTime(2026, 7, 20, 8),
    ),
  ];

  @override
  Future<SyncSummary> flush() async {
    flushes++;
    if (!armed) {
      return const SyncSummary(synced: 0, rejected: 0, stillPending: 1);
    }
    if (failure case final failure?) throw failure;
    return summary;
  }
}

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
  expect(find.text('1 absensi menunggu dikirim.'), findsOneWidget);
  // The page's own send on opening shows nothing.
  expect(find.byType(SnackBar), findsNothing);

  final opened = queue.flushes;
  queue.armed = true;
  await tester.tap(find.text('Kirim'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 500));
  expect(queue.flushes, opened + 1);
  return queue;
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

  testWidgets('rejected by the server: error', (tester) async {
    await _send(
      tester,
      _Queue(
        summary: const SyncSummary(synced: 0, rejected: 1, stillPending: 0),
      ),
    );
    expect(find.text('Absensi ditolak server. Periksa detailnya.'), findsOne);
    expect(
      find.widgetWithIcon(SnackBar, Icons.error_outline_rounded),
      findsOneWidget,
    );
  }, variant: fuchsia);

  testWidgets('still waiting, no reason recorded: error', (tester) async {
    await _send(
      tester,
      _Queue(
        summary: const SyncSummary(synced: 0, rejected: 0, stillPending: 1),
      ),
    );
    expect(
      find.text('Gagal mengirim: menunggu koneksi. Coba lagi.'),
      findsOneWidget,
    );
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
        lastError: 'No internet connection.',
      ),
    );
    expect(find.text('Gagal mengirim: No internet connection.'), findsOne);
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
    expect(
      find.text('Gagal mengirim: Bad state: queue unavailable'),
      findsOneWidget,
    );
    expect(
      find.widgetWithIcon(SnackBar, Icons.error_outline_rounded),
      findsOneWidget,
    );
  }, variant: fuchsia);
}
