import 'package:aura_mobile/core/device/device_time_providers.dart';
import 'package:aura_mobile/core/device/trusted_time_providers.dart';
import 'package:aura_mobile/core/location/location_result.dart';
import 'package:aura_mobile/core/network/connectivity_providers.dart';
import 'package:aura_mobile/core/providers/core_providers.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/local/offline_providers.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_locations_provider.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/automatic_time_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/current_location_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/current_location_state.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/trusted_attendance_date_provider.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/trusted_time_status_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/screens/attendance_presence_screen.dart';
import 'package:aura_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:aura_mobile/shared/utils/captured_at.dart';
import 'package:aura_mobile/shared/widgets/aura_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../post_sync_refresh_test_support.dart';

/// A capture the server rejects, told through the real Presensi screen: the
/// production queue controller, sync service, repository and Retrofit client
/// run with [FakeAttendanceBackend] at the HTTP boundary; only device seams
/// and storage (in memory) are faked.

const _position = GeoPosition(
  latitude: scenarioLatitude,
  longitude: scenarioLongitude,
  accuracy: 5,
);

const _leaveReason =
    'Hari ini Anda sedang dalam masa Izin yang telah disetujui, sehingga '
    'tidak dapat melakukan Check In.';

const _lateReason =
    'Check In untuk mode ini hanya dapat dilakukan hingga pukul 17:00. '
    'Waktu Check In telah terlewati.';

class _Location extends CurrentLocation {
  @override
  CurrentLocationState build() => const CurrentLocationState.success(_position);

  @override
  Future<void> fetch() async {}

  @override
  Future<GeoPosition?> acquireFresh() async => _position;
}

class _AutomaticTime extends AutomaticTimeStatus {
  @override
  Future<bool?> build() async => true;
}

class _TrustedTimeReady extends TrustedTimeStatus {
  @override
  Future<bool> build() async => true;
}

class _NoOffices extends AttendanceLocations {
  @override
  Future<List<AttendanceLocationModel>> build() async => const [];
}

Future<void> _openPresensi(
  WidgetTester tester, {
  required FakeAttendanceBackend backend,
  required MemoryAttendanceQueueStore queue,
  required SteppedTrustedTime clock,
}) async {
  tester.view.physicalSize = const Size(393, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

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
      trustedTimeServiceProvider.overrideWith((ref) async => clock),
      currentLocationProvider.overrideWith(_Location.new),
      automaticTimeStatusProvider.overrideWith(_AutomaticTime.new),
      trustedTimeStatusProvider.overrideWith(_TrustedTimeReady.new),
      trustedAttendanceDateProvider.overrideWithValue(
        AsyncData(scenarioDayKey),
      ),
      attendanceLocationsProvider.overrideWith(_NoOffices.new),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: AttendancePresenceScreen()),
    ),
  );
  await _pumpFrames(tester);
}

/// One second of frames: the live clock ticks every second, so the screen
/// never settles on its own.
Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _dialog() => find.byType(AuraAlertDialog);

void main() {
  final fuchsia = TargetPlatformVariant.only(TargetPlatform.fuchsia);

  testWidgets(
    'a Check In the server refuses at once is told in exactly one dialog, '
    'read for good with "Mengerti"',
    (tester) async {
      final backend = FakeAttendanceBackend()
        ..dashboardReplies.add(dashboardJson())
        ..checkInRejection = _leaveReason;
      final queue = MemoryAttendanceQueueStore();
      await _openPresensi(
        tester,
        backend: backend,
        queue: queue,
        clock: SteppedTrustedTime(scenarioAt(9, 5)),
      );

      await tester.tap(find.byType(FilledButton).at(0));
      await _pumpFrames(tester);
      await tester.tap(find.text('WFH'));
      await tester.pump();
      await tester.tap(find.text('Absen'));
      await _pumpFrames(tester);

      expect(backend.calls, contains('POST /attendance/check-in'));
      expect(_dialog(), findsOneWidget);
      expect(find.text('Absensi Tidak Tercatat'), findsOneWidget);
      expect(find.textContaining('Check In · WFH'), findsOneWidget);
      expect(find.textContaining('09:05'), findsOneWidget);
      expect(find.textContaining('Alasan: $_leaveReason'), findsOneWidget);
      // The former capture dialog no longer doubles it, nor does a snackbar.
      expect(find.text('Tidak dapat melakukan absensi'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);

      await tester.tap(find.text('Mengerti'));
      await _pumpFrames(tester);
      expect(_dialog(), findsNothing);
      await _pumpFrames(tester);
      expect(_dialog(), findsNothing);

      final stored = (await queue.allEntries(scenarioUserId)).single;
      expect(stored.status, QueuedEventStatus.rejected);
      expect(stored.lastError, _leaveReason);
      expect(stored.rejectionSeenAt, isNotNull);
      // Today's history is unchanged: nothing was recorded.
      expect(find.text('Belum ada absensi hari ini.'), findsOneWidget);
    },
    variant: fuchsia,
  );

  testWidgets(
    'a capture queued offline and refused when Presensi sends it is told with '
    'its type, time and reason; Back does not dismiss it',
    (tester) async {
      final backend = FakeAttendanceBackend()
        ..dashboardReplies.add(dashboardJson())
        ..checkInRejection = _lateReason;
      final queue = MemoryAttendanceQueueStore();
      await queue.save(
        AttendanceQueueEntry(
          clientEventId: 'offline-1',
          userId: scenarioUserId,
          type: AttendanceEventType.checkIn,
          workMode: 'wfo',
          latitude: '3.5952000',
          longitude: '98.6722000',
          capturedAt: formatCapturedAt(scenarioAt(19, 21)),
          officeId: 5,
          officeName: 'Kantor Pusat',
          officeLatitude: '3.5952000',
          officeLongitude: '98.6722000',
          officeRadius: 200,
          attempts: 1,
          lastError: 'No internet connection.',
          createdAt: scenarioAt(19, 21),
        ),
      );
      await _openPresensi(
        tester,
        backend: backend,
        queue: queue,
        clock: SteppedTrustedTime(scenarioAt(20)),
      );

      expect(backend.calls, contains('POST /attendance/check-in'));
      expect(_dialog(), findsOneWidget);
      expect(find.textContaining('Check In · WFO'), findsOneWidget);
      expect(find.textContaining('19:21'), findsOneWidget);
      expect(find.textContaining('Alasan: $_lateReason'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await _pumpFrames(tester);
      expect(_dialog(), findsOneWidget);

      await tester.tap(find.text('Mengerti'));
      await _pumpFrames(tester);
      expect(_dialog(), findsNothing);
      final stored = (await queue.allEntries(scenarioUserId)).single;
      expect(stored.rejectionSeenAt, isNotNull);
      expect(stored.officeName, 'Kantor Pusat');
      expect(stored.capturedAt, formatCapturedAt(scenarioAt(19, 21)));
    },
    variant: fuchsia,
  );
}
