import 'dart:async';

import 'package:aura_mobile/app/router/routes.dart';
import 'package:aura_mobile/core/network/connectivity_providers.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/local/dashboard_cache_store.dart';
import 'package:aura_mobile/features/attendance/data/local/offline_providers.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/data/sync/attendance_sync_service.dart';
import 'package:aura_mobile/features/attendance/data/sync/sync_providers.dart';
import 'package:aura_mobile/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_dashboard_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/trusted_attendance_date_provider.dart';
import 'package:aura_mobile/features/attendance/presentation/widgets/rejected_attendance_notice.dart';
import 'package:aura_mobile/features/auth/data/models/user_model.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_notifier.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_state.dart';
import 'package:aura_mobile/features/home/presentation/screens/home_screen.dart';
import 'package:aura_mobile/shared/widgets/aura_dialog.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../post_sync_refresh_test_support.dart';

// The "Absensi Tidak Tercatat" dialog: when it shows (only on a page that is
// on top, in the foreground), that it shows a rejection once, and that
// "Mengerti" is final. The queue controller is the real one; the server is a
// sync engine that refuses every capture it is sent.

const _user = UserModel(id: 7, name: 'Nadhira Amalia', role: 'intern');

const _lateReason =
    'Check In untuk mode ini hanya dapat dilakukan hingga pukul 17:00. '
    'Waktu Check In telah terlewati.';
const _orphanReason = 'Anda harus Check In terlebih dahulu sebelum Check Out.';

class _Auth extends AuthNotifier {
  @override
  Future<AuthState> build() async => AuthState.authenticated(_user);
}

/// A server that refuses every capture it is sent, with the reason given for
/// it in [reasons].
class _RefusingServer extends AttendanceSyncService {
  _RefusingServer(this.queue) : super(queue, _NoRepository());

  final MemoryAttendanceQueueStore queue;
  final reasons = <String, String>{};

  @override
  Future<SyncSummary> flush(int userId) async {
    final pending = await queue.pendingEntries(userId);
    for (final entry in pending) {
      await queue.updateIfPresent(
        entry.copyWith(
          status: QueuedEventStatus.rejected,
          attempts: entry.attempts + 1,
          lastError: reasons[entry.clientEventId],
        ),
      );
    }
    return SyncSummary(synced: 0, rejected: pending.length, stillPending: 0);
  }
}

class _NoRepository implements AttendanceRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// A plain page with a link per entry of [links].
class _Page extends StatelessWidget {
  const _Page(this.title, {this.links = const []});

  final String title;
  final List<String> links;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Column(
      children: [
        for (final link in links)
          TextButton(
            onPressed: () => context.push(link),
            child: Text('ke $link'),
          ),
        // Another dialog of the page, like Presensi's type picker or alerts.
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Dialog lain'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          ),
          child: const Text('buka dialog lain'),
        ),
      ],
    ),
  );
}

/// The app under test: Beranda and Presensi host the dialog (as Home and
/// Presensi do), Formulir does not (as any other page).
class _App {
  _App(this.queue);

  final MemoryAttendanceQueueStore queue;
  late final server = _RefusingServer(queue);
  final network = StreamController<List<ConnectivityResult>>.broadcast();
  late final GoRouter router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const RejectedAttendanceNotice(
          child: _Page('Beranda', links: ['/presensi', '/formulir']),
        ),
      ),
      GoRoute(
        path: '/presensi',
        builder: (_, _) => const RejectedAttendanceNotice(
          child: _Page('Presensi', links: ['/formulir']),
        ),
      ),
      GoRoute(path: '/formulir', builder: (_, _) => const _Page('Formulir')),
    ],
  );

  Future<void> pump(WidgetTester tester) async {
    addTearDown(router.dispose);
    addTearDown(network.close);
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        authProvider.overrideWith(_Auth.new),
        attendanceQueueStoreProvider.overrideWith((ref) async => queue),
        attendanceSyncServiceProvider.overrideWith((ref) async => server),
        connectivityChangesProvider.overrideWith((ref) => network.stream),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        key: UniqueKey(),
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// A capture queued offline earlier, which the server refuses with [reason]
  /// as soon as the device is back online.
  Future<void> refuse(
    WidgetTester tester,
    String id, {
    required String capturedAt,
    required String reason,
    AttendanceEventType type = AttendanceEventType.checkIn,
  }) async {
    await queue.save(
      AttendanceQueueEntry(
        clientEventId: id,
        userId: _user.id,
        type: type,
        workMode: type == AttendanceEventType.checkIn ? 'wfo' : null,
        capturedAt: capturedAt,
        attempts: 1,
        lastError: 'Tidak dapat terhubung ke server AURA.',
        createdAt: DateTime.parse(capturedAt.substring(0, 19)),
      ),
    );
    server.reasons[id] = reason;
    // Back online: the queue sends itself, in the background.
    network.add([ConnectivityResult.wifi]);
    await tester.pumpAndSettle();
  }
}

Finder _dialog() => find.byType(AuraAlertDialog);

Future<void> _acknowledge(WidgetTester tester) async {
  await tester.tap(find.text('Mengerti'));
  await tester.pumpAndSettle();
}

Future<void> _lifecycle(
  WidgetTester tester,
  List<AppLifecycleState> states,
) async {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

void main() {
  test('the message lists type, mode, the recorded day and time, and the '
      'server reason', () {
    final message = rejectedAttendanceMessage([
      AttendanceQueueEntry(
        clientEventId: 'a',
        type: AttendanceEventType.checkIn,
        workMode: 'wfo',
        capturedAt: '2026-12-17T19:21:05+07:00',
        lastError: _lateReason,
        createdAt: DateTime(2026, 12, 17, 19, 21, 5),
      ),
      AttendanceQueueEntry(
        clientEventId: 'b',
        type: AttendanceEventType.checkOut,
        capturedAt: '2026-12-17T19:40:12+08:00',
        lastError: '  ',
        createdAt: DateTime(2026, 12, 17, 19, 40, 12),
      ),
    ]);

    expect(
      message,
      'Absensi berikut tersimpan di perangkat, tetapi ditolak server saat '
      'dikirim.\n'
      '\n'
      'Check In · WFO\n'
      'Kamis, 17 Desember 2026 · 19:21 WIB\n'
      'Alasan: $_lateReason\n'
      '\n'
      'Check Out\n'
      'Kamis, 17 Desember 2026 · 19:40 WITA\n'
      'Alasan: Server menolak absensi ini.',
    );
  });

  testWidgets('a rejection found by a background sync is shown once; only '
      '"Mengerti" closes it, and that is stored', (tester) async {
    final app = _App(MemoryAttendanceQueueStore());
    await app.pump(tester);
    expect(_dialog(), findsNothing);

    await app.refuse(
      tester,
      'late',
      capturedAt: '2026-12-17T19:21:05+07:00',
      reason: _lateReason,
    );

    expect(_dialog(), findsOneWidget);
    expect(find.text('Absensi Tidak Tercatat'), findsOneWidget);
    expect(find.textContaining('Check In · WFO'), findsOneWidget);
    expect(find.textContaining('19:21 WIB'), findsOneWidget);
    expect(find.textContaining(_lateReason), findsOneWidget);

    // Neither Back nor a tap outside dismisses it.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(_dialog(), findsOneWidget);

    await _acknowledge(tester);
    expect(_dialog(), findsNothing);
    final stored = (await app.queue.allEntries(_user.id)).single;
    expect(stored.rejectionSeenAt, isNotNull);
    expect(stored.status, QueuedEventStatus.rejected);
    expect(stored.lastError, _lateReason);

    // Nothing brings it back: another sync, a resume, a rebuild.
    app.network.add([ConnectivityResult.mobile]);
    await tester.pumpAndSettle();
    await _lifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    expect(_dialog(), findsNothing);
  });

  testWidgets('never twice: with Presensi over Beranda only Presensi shows it, '
      'and Beranda shows nothing once it is read', (tester) async {
    final app = _App(MemoryAttendanceQueueStore());
    await app.pump(tester);
    await tester.tap(find.text('ke /presensi'));
    await tester.pumpAndSettle();

    await app.refuse(
      tester,
      'late',
      capturedAt: '2026-12-17T19:21:05+07:00',
      reason: _lateReason,
    );
    expect(_dialog(), findsOneWidget);

    await _acknowledge(tester);
    app.router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Beranda'), findsOneWidget);
    expect(_dialog(), findsNothing);
  });

  testWidgets('waits while another page is on top, and shows on the way back', (
    tester,
  ) async {
    final app = _App(MemoryAttendanceQueueStore());
    await app.pump(tester);
    await tester.tap(find.text('ke /formulir'));
    await tester.pumpAndSettle();

    await app.refuse(
      tester,
      'late',
      capturedAt: '2026-12-17T19:21:05+07:00',
      reason: _lateReason,
    );
    // Not over the form: it could be closed by the form's own pop.
    expect(_dialog(), findsNothing);

    app.router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Beranda'), findsOneWidget);
    expect(_dialog(), findsOneWidget);
  });

  testWidgets('never stacked on another dialog of the page: waits until it '
      'closes', (tester) async {
    final app = _App(MemoryAttendanceQueueStore());
    await app.pump(tester);
    await tester.tap(find.text('buka dialog lain'));
    await tester.pumpAndSettle();

    await app.refuse(
      tester,
      'late',
      capturedAt: '2026-12-17T19:21:05+07:00',
      reason: _lateReason,
    );
    expect(find.text('Dialog lain'), findsOneWidget);
    expect(_dialog(), findsNothing);

    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    expect(find.text('Dialog lain'), findsNothing);
    expect(_dialog(), findsOneWidget);
  });

  testWidgets('waits while the app is not in the foreground (still drawn, '
      'e.g. under a system dialog), and shows when it is', (tester) async {
    final app = _App(MemoryAttendanceQueueStore());
    await app.pump(tester);
    await _lifecycle(tester, [AppLifecycleState.inactive]);

    await app.refuse(
      tester,
      'late',
      capturedAt: '2026-12-17T19:21:05+07:00',
      reason: _lateReason,
    );
    expect(_dialog(), findsNothing);

    await _lifecycle(tester, [AppLifecycleState.resumed]);
    expect(_dialog(), findsOneWidget);
  });

  testWidgets('waits while the app is in the background, and shows on resume', (
    tester,
  ) async {
    final app = _App(MemoryAttendanceQueueStore());
    await app.pump(tester);
    await _lifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);

    await app.refuse(
      tester,
      'late',
      capturedAt: '2026-12-17T19:21:05+07:00',
      reason: _lateReason,
    );
    expect(_dialog(), findsNothing);

    await _lifecycle(tester, [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    expect(_dialog(), findsOneWidget);
  });

  testWidgets('two rejections come in one dialog, oldest capture first', (
    tester,
  ) async {
    final app = _App(MemoryAttendanceQueueStore());
    await app.pump(tester);
    await app.queue.save(
      AttendanceQueueEntry(
        clientEventId: 'out',
        userId: _user.id,
        type: AttendanceEventType.checkOut,
        capturedAt: '2026-12-17T19:40:12+07:00',
        createdAt: DateTime(2026, 12, 17, 19, 40, 12),
      ),
    );
    app.server.reasons['out'] = _orphanReason;
    await app.refuse(
      tester,
      'in',
      capturedAt: '2026-12-17T19:21:05+07:00',
      reason: _lateReason,
    );

    expect(_dialog(), findsOneWidget);
    final text = tester.widget<AuraAlertDialog>(_dialog()).message;
    expect(text.indexOf('19:21'), lessThan(text.indexOf('19:40')));
    expect(text, contains(_orphanReason));

    await _acknowledge(tester);
    expect(_dialog(), findsNothing);
    expect(
      (await app.queue.allEntries(
        _user.id,
      )).every((e) => e.rejectionSeenAt != null),
      isTrue,
    );
  });

  testWidgets('one refused while the dialog is open comes next, on its own', (
    tester,
  ) async {
    final app = _App(MemoryAttendanceQueueStore());
    await app.pump(tester);
    await app.refuse(
      tester,
      'first',
      capturedAt: '2026-12-17T19:21:05+07:00',
      reason: _lateReason,
    );
    await app.refuse(
      tester,
      'second',
      capturedAt: '2026-12-17T19:40:12+07:00',
      reason: _orphanReason,
      type: AttendanceEventType.checkOut,
    );
    // Still the first dialog, unchanged.
    expect(_dialog(), findsOneWidget);
    expect(find.textContaining(_orphanReason), findsNothing);

    await _acknowledge(tester);
    expect(_dialog(), findsOneWidget);
    expect(find.textContaining(_orphanReason), findsOneWidget);
    expect(find.textContaining(_lateReason), findsNothing);

    await _acknowledge(tester);
    expect(_dialog(), findsNothing);
  });

  testWidgets('unread when the app closed: shown on the next start; read: '
      'never again', (tester) async {
    final queue = MemoryAttendanceQueueStore();
    final first = _App(queue);
    await first.pump(tester);
    await first.refuse(
      tester,
      'late',
      capturedAt: '2026-12-17T19:21:05+07:00',
      reason: _lateReason,
    );
    expect(_dialog(), findsOneWidget);

    // The app is killed with the dialog still open.
    await tester.pumpWidget(const SizedBox());
    await _App(queue).pump(tester);
    expect(_dialog(), findsOneWidget);
    await _acknowledge(tester);

    await tester.pumpWidget(const SizedBox());
    await _App(queue).pump(tester);
    expect(_dialog(), findsNothing);
  });

  testWidgets('taken away by a navigation before it was read, it shows again '
      'on the page that comes up', (tester) async {
    final app = _App(MemoryAttendanceQueueStore());
    await app.pump(tester);
    await tester.tap(find.text('ke /presensi'));
    await tester.pumpAndSettle();
    await app.refuse(
      tester,
      'late',
      capturedAt: '2026-12-17T19:21:05+07:00',
      reason: _lateReason,
    );
    expect(_dialog(), findsOneWidget);

    // A deep link replaces the whole stack under the open dialog.
    app.router.go('/');
    await tester.pumpAndSettle();

    expect(find.text('Beranda'), findsOneWidget);
    expect(_dialog(), findsOneWidget);
    expect(
      (await app.queue.allEntries(_user.id)).single.rejectionSeenAt,
      isNull,
    );
  });

  testWidgets('shows over the real Home screen', (tester) async {
    tester.view.physicalSize = const Size(393, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final queue = MemoryAttendanceQueueStore();
    await queue.save(
      AttendanceQueueEntry(
        clientEventId: 'late',
        userId: _user.id,
        type: AttendanceEventType.checkIn,
        workMode: 'wfh',
        capturedAt: '2026-12-17T19:21:05+07:00',
        status: QueuedEventStatus.rejected,
        attempts: 2,
        lastError: _lateReason,
        createdAt: DateTime(2026, 12, 17, 19, 21, 5),
      ),
    );
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        authProvider.overrideWith(_Auth.new),
        attendanceDashboardProvider.overrideWith(_Dashboard.new),
        trustedAttendanceDateProvider.overrideWithValue(
          const AsyncData('2026-12-18'),
        ),
        dashboardCacheStoreProvider.overrideWith((ref) async => _NoCache()),
        attendanceQueueStoreProvider.overrideWith((ref) async => queue),
        connectivityChangesProvider.overrideWith((ref) => const Stream.empty()),
      ],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      routes: [
        GoRoute(path: RoutePaths.home, builder: (_, _) => const HomeScreen()),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(_dialog(), findsOneWidget);
    expect(find.textContaining('Check In · WFH'), findsOneWidget);

    await _acknowledge(tester);
    expect(_dialog(), findsNothing);
    expect(
      (await queue.allEntries(_user.id)).single.rejectionSeenAt,
      isNotNull,
    );
  });
}

class _Dashboard extends AttendanceDashboardNotifier {
  @override
  Future<AttendanceDashboardModel> build() async =>
      const AttendanceDashboardModel(
        today: AttendanceTodayModel(
          date: '2026-12-18',
          isWorkingDay: true,
          workHours: WorkHoursModel(start: '08:00', end: '15:00'),
        ),
        summary: MonthlySummaryModel(month: '2026-12'),
      );

  @override
  Future<void> silentRefresh() async {}
}

class _NoCache implements DashboardCacheStore {
  @override
  Future<AttendanceDashboardModel?> read(int userId) async => null;

  @override
  Future<void> save(int userId, AttendanceDashboardModel dashboard) async {}
}
