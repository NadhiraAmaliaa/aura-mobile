import 'dart:async';

import 'package:aura_mobile/core/device/device_time_providers.dart';
import 'package:aura_mobile/core/device/trusted_time_providers.dart';
import 'package:aura_mobile/core/network/connectivity_providers.dart';
import 'package:aura_mobile/core/providers/core_providers.dart';
import 'package:aura_mobile/features/attendance/data/local/offline_providers.dart';
import 'package:aura_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:aura_mobile/core/location/location_providers.dart';
import 'package:aura_mobile/core/location/location_result.dart';
import 'package:aura_mobile/core/location/location_service.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/data/sync/attendance_sync_service.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_dashboard_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_locations_provider.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_queue_controller.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/automatic_time_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/trusted_attendance_date_provider.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/trusted_time_status_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/screens/attendance_presence_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../post_sync_refresh_test_support.dart';

// Leaving Presensi while GPS is still searching: the late fix must neither
// raise an error nor record anything.

const _fix = LocationSuccess(
  GeoPosition(latitude: -6.8516719, longitude: 107.5831051, accuracy: 5),
);

/// The page-open read answers at once unless [holdOpening]; the fix taken for
/// a capture waits for [capture].
class _Gps implements LocationService {
  _Gps({this.holdOpening = false});

  final bool holdOpening;
  final opening = Completer<LocationResult>();
  final capture = Completer<LocationResult>();

  @override
  Future<LocationResult> getCurrentPosition() async =>
      holdOpening ? opening.future : _fix;

  @override
  Future<LocationResult> getBestPosition({
    Duration warmUp = Duration.zero,
    double acceptableAccuracy = 0,
    double moderateAccuracy = 0,
    Duration settle = Duration.zero,
    Duration hardCap = Duration.zero,
  }) => capture.future;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;
}

class _Dashboard extends AttendanceDashboardNotifier {
  @override
  Future<AttendanceDashboardModel> build() async =>
      const AttendanceDashboardModel(
        today: AttendanceTodayModel(
          date: '2026-07-20',
          isWorkingDay: true,
          workHours: WorkHoursModel(start: '08:00', end: '17:00'),
        ),
        summary: MonthlySummaryModel(month: '2026-07'),
      );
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

class _Queue extends AttendanceQueueController {
  int captures = 0;

  @override
  Future<List<AttendanceQueueEntry>> build() async => const [];

  @override
  Future<SyncSummary> flush() async =>
      const SyncSummary(synced: 0, rejected: 0, stillPending: 0);

  @override
  Future<AttendanceQueueEntry> capture({
    required AttendanceEventType type,
    String? workMode,
    double? latitude,
    double? longitude,
    AttendanceLocationModel? office,
    AttendanceTodayModel? today,
    DateTime? at,
  }) async {
    captures++;
    throw StateError('Nothing may be recorded in these tests.');
  }
}

Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Opens Presensi over a first page, as the app does.
Future<_Queue> _open(WidgetTester tester, _Gps gps) async {
  tester.view.physicalSize = const Size(393, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final queue = _Queue();
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      locationServiceProvider.overrideWithValue(gps),
      attendanceDashboardProvider.overrideWith(_Dashboard.new),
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
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AttendancePresenceScreen(),
              ),
            ),
            child: const Text('Buka Presensi'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Buka Presensi'));
  await _frames(tester);
  expect(find.byType(AttendancePresenceScreen), findsOneWidget);
  return queue;
}

Future<void> _leave(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await _frames(tester);
  expect(find.byType(AttendancePresenceScreen), findsNothing);
}

void main() {
  final fuchsia = TargetPlatformVariant.only(TargetPlatform.fuchsia);

  testWidgets('while the page-open location is still being read', (
    tester,
  ) async {
    final gps = _Gps(holdOpening: true);
    final queue = await _open(tester, gps);
    await _leave(tester);

    gps.opening.complete(_fix);
    await _frames(tester);

    expect(tester.takeException(), isNull);
    expect(queue.captures, 0);
  }, variant: fuchsia);

  testWidgets(
    'while Check In waits for its fresh fix: nothing is recorded',
    (tester) async {
      final gps = _Gps();
      final queue = await _open(tester, gps);
      await tester.tap(find.byType(FilledButton).first);
      await _frames(tester);
      await tester.tap(find.text('Absen'));
      await _frames(tester);
      await _leave(tester);

      gps.capture.complete(_fix);
      await _frames(tester);

      expect(tester.takeException(), isNull);
      expect(queue.captures, 0);
    },
    variant: fuchsia,
  );
}

/// Leaving Presensi once a capture is recorded: the real queue, sync service
/// and repository, with the backend at the HTTP boundary.
void leaveAfterCapture() {
  final fuchsia = TargetPlatformVariant.only(TargetPlatform.fuchsia);

  Future<MemoryAttendanceQueueStore> open(
    WidgetTester tester,
    FakeAttendanceBackend backend,
    LocationService gps,
  ) async {
    tester.view.physicalSize = const Size(393, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final queue = MemoryAttendanceQueueStore();
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        currentUserIdProvider.overrideWithValue(scenarioUserId),
        dioProvider.overrideWithValue(dioFor(backend)),
        connectivityProvider.overrideWithValue(OnlineConnectivity()),
        attendanceQueueStoreProvider.overrideWith((ref) async => queue),
        dashboardCacheStoreProvider.overrideWith(
          (ref) async => MemoryDashboardCacheStore(),
        ),
        deviceTimeSettingsProvider.overrideWithValue(
          const AutomaticClockSettings(),
        ),
        trustedTimeServiceProvider.overrideWith(
          (ref) async => SteppedTrustedTime(scenarioAt(8, 30)),
        ),
        locationServiceProvider.overrideWithValue(gps),
        automaticTimeStatusProvider.overrideWith(_AutomaticTime.new),
        trustedTimeStatusProvider.overrideWith(_TrustedTime.new),
        trustedAttendanceDateProvider.overrideWithValue(
          AsyncData(scenarioDayKey),
        ),
        attendanceLocationsProvider.overrideWith(_Offices.new),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AttendancePresenceScreen(),
                ),
              ),
              child: const Text('Buka Presensi'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka Presensi'));
    await _frames(tester);
    return queue;
  }

  testWidgets(
    'a Check In already queued is kept and sent when Presensi is left '
    'while it is being sent',
    (tester) async {
      final backend = FakeAttendanceBackend()
        ..dashboardReplies.addAll([dashboardJson(), dashboardJson()])
        ..checkInRecord = attendanceRecordJson()
        ..checkInGate = Completer<void>();
      final gps = _Gps();
      final queue = await open(tester, backend, gps);

      await tester.tap(find.byType(FilledButton).first);
      await _frames(tester);
      await tester.tap(find.text('WFH'));
      await tester.pump();
      await tester.tap(find.text('Absen'));
      gps.capture.complete(_fix);
      await _frames(tester);

      // Recorded on the device, its send still in flight.
      expect(backend.calls, contains('POST /attendance/check-in'));
      final queued = (await queue.allEntries(scenarioUserId)).single;
      expect(queued.status, QueuedEventStatus.pending);

      await _leave(tester);
      backend.checkInGate!.complete();
      await _frames(tester);

      expect(tester.takeException(), isNull);
      final after = (await queue.allEntries(scenarioUserId)).single;
      expect(after.clientEventId, queued.clientEventId);
      expect(after.status, QueuedEventStatus.synced);
      expect(backend.postedEvents, hasLength(1));
    },
    variant: fuchsia,
  );

  testWidgets(
    'a Check In queued while the server cannot be reached stays queued when '
    'Presensi is left',
    (tester) async {
      final backend = FakeAttendanceBackend()
        ..dashboardReplies.addAll([dashboardJson(), dashboardJson()])
        ..checkInRejection = null
        ..checkInGate = Completer<void>();
      final gps = _Gps();
      final queue = await open(tester, backend, gps);

      await tester.tap(find.byType(FilledButton).first);
      await _frames(tester);
      await tester.tap(find.text('WFH'));
      await tester.pump();
      await tester.tap(find.text('Absen'));
      gps.capture.complete(_fix);
      await _frames(tester);
      await _leave(tester);
      // The send never gets an answer (the app is left before it does).
      await _frames(tester);

      final queued = (await queue.allEntries(scenarioUserId)).single;
      expect(queued.status, QueuedEventStatus.pending);
      expect(queued.workMode, 'wfh');
      backend.checkInGate!.complete();
      await _frames(tester);
    },
    variant: fuchsia,
  );
}
