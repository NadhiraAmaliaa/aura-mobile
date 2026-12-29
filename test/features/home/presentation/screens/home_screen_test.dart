import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aura_mobile/app/router/routes.dart';
import 'package:aura_mobile/features/attendance/data/local/dashboard_cache_store.dart';
import 'package:aura_mobile/features/attendance/data/local/offline_providers.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_dashboard_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_queue_controller.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/trusted_attendance_date_provider.dart';
import 'package:aura_mobile/features/auth/data/models/user_model.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_notifier.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_state.dart';
import 'package:aura_mobile/features/home/presentation/screens/home_screen.dart';
import 'package:aura_mobile/features/home/presentation/widgets/home_artwork.dart';
import 'package:aura_mobile/features/home/presentation/widgets/home_header.dart';
import 'package:aura_mobile/features/home/presentation/widgets/home_motivation_banner.dart';
import 'package:aura_mobile/features/home/presentation/widgets/home_overview_card.dart';
import 'package:aura_mobile/shared/theme/system_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const _user = UserModel(
  id: 7,
  name: 'Nadhira Amalia',
  role: 'intern',
  intern: InternModel(
    id: 2,
    nim: '8005312',
    status: 'active',
    institutionType: InstitutionType.higherEducation,
    division: 'Bagian Operasional',
    program: 'Program Magang',
  ),
);

const _dashboard = AttendanceDashboardModel(
  today: AttendanceTodayModel(
    date: '2026-07-22',
    isWorkingDay: true,
    workHours: WorkHoursModel(start: '08:00', end: '17:00'),
    attendance: AttendanceModel(
      id: 4,
      checkInTime: '07:37',
      status: 'present',
      statusLabel: 'Hadir',
      workMode: 'dinas',
      workModeLabel: 'Dinas',
    ),
  ),
  summary: MonthlySummaryModel(month: '2026-07'),
);

/// The same day, after the check-out was recorded too.
final _checkedOut = _dashboard.copyWith(
  today: _dashboard.today.copyWith(
    attendance: _dashboard.today.attendance!.copyWith(checkOutTime: '16:05'),
  ),
);

/// The same day, before any check-in.
final _notCheckedIn = _dashboard.copyWith(
  today: _dashboard.today.copyWith(attendance: null),
);

/// Dashboard snapshots stored on the device, by user id. Reads wait for
/// [gate] when one is set.
class _StoredDashboards implements DashboardCacheStore {
  _StoredDashboards(this.byUser, {this.gate});

  final Map<int, AttendanceDashboardModel> byUser;
  final Completer<void>? gate;

  @override
  Future<AttendanceDashboardModel?> read(int userId) async {
    await gate?.future;
    return byUser[userId];
  }

  @override
  Future<void> save(int userId, AttendanceDashboardModel dashboard) async =>
      byUser[userId] = dashboard;
}

class _Auth extends AuthNotifier {
  _Auth(this.user);

  final UserModel user;
  bool loggedOut = false;

  @override
  Future<AuthState> build() async => AuthState.authenticated(user);

  @override
  Future<void> logout() async {
    loggedOut = true;
    state = const AsyncData(AuthState.unauthenticated());
  }
}

class _Dashboard extends AttendanceDashboardNotifier {
  _Dashboard(this.load);

  final Future<AttendanceDashboardModel> Function() load;
  int loads = 0;

  @override
  Future<AttendanceDashboardModel> build() {
    loads++;
    return load();
  }

  @override
  Future<void> refresh() async {
    loads++;
    state = const AsyncLoading();
    state = await AsyncValue.guard(load);
  }

  @override
  Future<void> silentRefresh() async {
    loads++;
    final refreshed = await AsyncValue.guard(load);
    if (refreshed is AsyncData<AttendanceDashboardModel>) state = refreshed;
  }
}

Future<
  ({
    ProviderContainer container,
    GoRouter router,
    _Auth auth,
    _Dashboard dashboard,
  })
>
_pumpHome(
  WidgetTester tester, {
  UserModel user = _user,
  AttendanceDashboardModel data = _dashboard,
  Future<AttendanceDashboardModel> Function()? load,
  int pending = 0,
  AsyncValue<String?> currentDate = const AsyncData('2026-07-22'),
  Stream<String?>? currentDates,
  Map<int, AttendanceDashboardModel> stored = const {},
  Completer<void>? storedRead,
  double width = 390,
  double height = 1000,
  double textScale = 1,
  bool settle = true,
}) async {
  const pixelRatio = bool.fromEnvironment('HOME_PREVIEW') ? 2.0 : 1.0;
  tester.view.physicalSize = Size(width * pixelRatio, height * pixelRatio);
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final auth = _Auth(user);
  final dashboard = _Dashboard(load ?? () async => data);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      authProvider.overrideWith(() => auth),
      attendanceDashboardProvider.overrideWith(() => dashboard),
      pendingAttendanceCountProvider.overrideWith((ref) => pending),
      // No rejection notice: Home's dialog is tested on its own.
      unseenRejectedAttendancesProvider.overrideWithValue(const []),
      if (currentDates != null)
        trustedAttendanceDateProvider.overrideWith((ref) => currentDates)
      else
        trustedAttendanceDateProvider.overrideWithValue(currentDate),
      dashboardCacheStoreProvider.overrideWith(
        (ref) async => _StoredDashboards({...stored}, gate: storedRead),
      ),
    ],
  );
  addTearDown(container.dispose);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: RoutePaths.home,
        name: RouteNames.home,
        builder: (_, _) => const HomeScreen(),
      ),
      for (final path in [
        RoutePaths.profile,
        RoutePaths.attendance,
        RoutePaths.leave,
      ])
        GoRoute(
          path: path,
          builder: (_, _) => Scaffold(body: Text('Destination $path')),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: router,
        themeMode: ThemeMode.dark,
        darkTheme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: RepaintBoundary(
            key: const ValueKey('home-preview'),
            child: child,
          ),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
  return (
    container: container,
    router: router,
    auth: auth,
    dashboard: dashboard,
  );
}

/// Writes `build/home-preview/<name>.png` when run with HOME_PREVIEW, for
/// visual comparison against the design reference.
Future<void> _capturePreview(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('HOME_PREVIEW')) return;
  await tester.runAsync(() async {
    final context = tester.element(find.byType(HomeScreen));
    for (final image in tester.widgetList<Image>(find.byType(Image))) {
      await precacheImage(image.image, context);
    }
  });
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('home-preview')),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory('build/home-preview').create(recursive: true);
    await File(
      'build/home-preview/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

/// Images decoded from the asset at [path].
Finder _asset(String path) => find.byWidgetPredicate(
  (widget) =>
      widget is Image &&
      widget.image is ResizeImage &&
      (widget.image as ResizeImage).imageProvider == AssetImage(path),
);

/// Rect of the tappable surface around a menu entry's title.
Rect _menuRect(WidgetTester tester, String title) => tester.getRect(
  find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fontPath = Platform.environment['HOME_PREVIEW_FONT'];
    if (fontPath == null) return;
    final loader = FontLoader('Roboto')
      ..addFont(File(fontPath).readAsBytes().then(ByteData.sublistView));
    await loader.load();
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(
        File(
          '${File(fontPath).parent.path}/materialicons-regular.otf',
        ).readAsBytes().then(ByteData.sublistView),
      );
    await iconLoader.load();
  });
  testWidgets(
    'shows real identity, dated attendance and times without unsupported UI',
    (tester) async {
      final harness = await _pumpHome(tester);
      // Greeted by first name; the card keeps the full one.
      expect(find.text('Nadhira'), findsOneWidget);
      expect(find.text('Nadhira Amalia'), findsOneWidget);
      expect(find.text('NIM: 8005312'), findsOneWidget);
      expect(find.text('Bagian Operasional'), findsOneWidget);
      expect(find.text('Absensi, 22 Juli 2026'), findsOneWidget);
      expect(find.text('07:37'), findsOneWidget);
      expect(find.text('--:--'), findsOneWidget);
      // Home is a compact summary: status and work mode are not shown here,
      // but the Dinas attendance itself is untouched in the dashboard state.
      expect(find.text('Dinas'), findsNothing);
      expect(find.text('Hadir'), findsNothing);
      final attendance = harness.container
          .read(attendanceDashboardProvider)
          .value!
          .today
          .attendance!;
      expect(attendance.workMode, 'dinas');
      expect(attendance.statusLabel, 'Hadir');
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      expect(find.textContaining('Absensi hari ini,'), findsNothing);
      expect(find.text('00:00'), findsNothing);
      expect(find.text('Tepat waktu'), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byIcon(Icons.notifications), findsNothing);
      expect(find.text('SPD'), findsNothing);
      expect(tester.takeException(), isNull);
      await _capturePreview(tester, 'home');
    },
  );

  testWidgets(
    'a snapshot cached on an earlier day shows the trusted date, empty times',
    (tester) async {
      final harness = await _pumpHome(
        tester,
        pending: 1,
        currentDate: const AsyncData('2026-07-23'),
      );
      expect(find.text('Absensi, 23 Juli 2026'), findsOneWidget);
      expect(find.text('Absensi, 22 Juli 2026'), findsNothing);
      expect(find.text('--:--'), findsNWidgets(2));
      expect(find.text('07:37'), findsNothing);
      // A pending capture stays a separate notice, never a confirmed time.
      expect(
        find.text('Absensi tersimpan dan menunggu sinkronisasi.'),
        findsOneWidget,
      );
      // Presentation only: the cached snapshot itself is left intact.
      expect(
        harness.container
            .read(attendanceDashboardProvider)
            .value!
            .today
            .attendance!
            .checkInTime,
        '07:37',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('without a trusted date the snapshot keeps its date and times', (
    tester,
  ) async {
    await _pumpHome(tester, currentDate: const AsyncData(null));
    expect(find.text('Absensi, 22 Juli 2026'), findsOneWidget);
    expect(find.text('07:37'), findsOneWidget);
    expect(find.text('--:--'), findsOneWidget);
  });

  for (final (type, nim, shown) in [
    (InstitutionType.school, '0012345678', 'NISN: 0012345678'),
    (null, '8005312', 'Nomor Identitas: 8005312'),
  ]) {
    testWidgets('names the identifier "$shown" for institution type $type', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        user: _user.copyWith(
          intern: _user.intern!.copyWith(institutionType: type, nim: nim),
        ),
      );
      expect(find.text(shown), findsOneWidget);
      expect(find.text('NIM: $nim'), findsNothing);
    });
  }

  testWidgets('names the identifier as the server names the type', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      user: _user.copyWith(
        intern: _user.intern!.copyWith(
          institutionType: 'pekerja_casual',
          nim: '00123A',
          serverIdentifierLabel: 'Nomor Pekerja',
          usesStudyProgram: false,
        ),
      ),
    );
    expect(find.text('Nomor Pekerja: 00123A'), findsOneWidget);
  });

  testWidgets('missing identity and attendance never become invented values', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      user: const UserModel(id: 8, name: 'Peserta Magang', role: 'intern'),
      data: _dashboard.copyWith(
        today: _dashboard.today.copyWith(attendance: null),
      ),
    );
    expect(find.textContaining('NIM'), findsNothing);
    expect(find.textContaining('NISN'), findsNothing);
    expect(find.text('--:--'), findsNWidgets(2));
    expect(find.text('null'), findsNothing);
    expect(find.text('Hadir'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pending captures stay distinct from confirmed times', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      pending: 2,
      data: _dashboard.copyWith(
        today: _dashboard.today.copyWith(attendance: null),
      ),
    );
    expect(
      find.text('Absensi tersimpan dan menunggu sinkronisasi.'),
      findsOneWidget,
    );
    expect(find.text('--:--'), findsNWidgets(2));
    expect(find.text('Hadir'), findsNothing);
    expect(find.text('07:37'), findsNothing);
  });

  testWidgets('leave and non-working days keep Home to the date and times', (
    tester,
  ) async {
    final harness = await _pumpHome(
      tester,
      data: _dashboard.copyWith(
        today: _dashboard.today.copyWith(
          attendance: null,
          isWorkingDay: false,
          leave: const TodayLeaveModel(type: 'sakit', typeLabel: 'Sakit'),
        ),
      ),
    );
    expect(find.text('Absensi, 22 Juli 2026'), findsOneWidget);
    expect(find.text('--:--'), findsNWidgets(2));
    expect(find.text('Sedang Sakit'), findsNothing);
    expect(find.text('Hari libur'), findsNothing);
    expect(find.text('Hadir'), findsNothing);
    // Presentation only: the leave and holiday data are still loaded.
    final today = harness.container
        .read(attendanceDashboardProvider)
        .value!
        .today;
    expect(today.leave?.typeLabel, 'Sakit');
    expect(today.isWorkingDay, isFalse);
  });

  for (final destination in [
    (label: 'Profil', path: RoutePaths.profile),
    (label: 'Absensi', path: RoutePaths.attendance),
    (label: 'Izin', path: RoutePaths.leave),
  ]) {
    testWidgets('${destination.label} preserves push navigation and back', (
      tester,
    ) async {
      final harness = await _pumpHome(tester);
      await tester.ensureVisible(find.text(destination.label));
      await tester.tap(find.text(destination.label));
      await tester.pumpAndSettle();
      expect(find.text('Destination ${destination.path}'), findsOneWidget);
      harness.router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(harness.dashboard.loads, 1);
    });

    testWidgets('${destination.label} card navigates from anywhere on it', (
      tester,
    ) async {
      await _pumpHome(tester);
      await tester.ensureVisible(find.text(destination.label));
      await tester.pumpAndSettle();
      // Bottom-right corner, where the removed arrow button used to be.
      final card = _menuRect(tester, destination.label);
      await tester.tapAt(card.bottomRight - const Offset(14, 14));
      await tester.pumpAndSettle();
      expect(find.text('Destination ${destination.path}'), findsOneWidget);
    });
  }

  testWidgets('logout calls the existing authentication notifier', (
    tester,
  ) async {
    final harness = await _pumpHome(tester);
    await tester.tap(find.byTooltip('Keluar'));
    await tester.pump();
    expect(harness.auth.loggedOut, isTrue);
    expect(harness.container.read(authProvider).value, isA<Unauthenticated>());
  });

  testWidgets('loading attendance leaves navigation available', (tester) async {
    final response = Completer<AttendanceDashboardModel>();
    await _pumpHome(tester, load: () => response.future, settle: false);
    expect(find.bySemanticsLabel('Memuat absensi'), findsOneWidget);
    await tester.ensureVisible(find.text('Profil'));
    await tester.tap(find.text('Profil'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Destination /profile'), findsOneWidget);
    response.complete(_dashboard);
    await tester.pumpAndSettle();
  });

  testWidgets('attendance errors are local and retry can recover', (
    tester,
  ) async {
    var calls = 0;
    await _pumpHome(
      tester,
      load: () async {
        if (calls++ == 0) throw StateError('Unavailable');
        return _dashboard;
      },
    );
    expect(find.text('Data absensi belum tersedia.'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('07:37'), findsOneWidget);
    expect(calls, 2);
  });

  testWidgets('profile changes update Home without reloading attendance', (
    tester,
  ) async {
    final harness = await _pumpHome(tester);
    harness.auth.updateUser(_user.copyWith(name: 'Nama Diperbarui'));
    await tester.pumpAndSettle();
    expect(find.text('Nama'), findsOneWidget);
    expect(find.text('Nama Diperbarui'), findsOneWidget);
    expect(find.text('Nadhira'), findsNothing);
    expect(find.text('Nadhira Amalia'), findsNothing);
    expect(harness.dashboard.loads, 1);
  });

  testWidgets('menu exposes an accessible tap action', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await _pumpHome(tester);
      const label = 'Profil';
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        matchesSemantics(label: label, isButton: true, hasTapAction: true),
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('pull to refresh keeps the times on screen while it reloads', (
    tester,
  ) async {
    final reload = Completer<AttendanceDashboardModel>();
    var calls = 0;
    final harness = await _pumpHome(
      tester,
      load: () => calls++ == 0 ? Future.value(_dashboard) : reload.future,
    );
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // The pull indicator shows the request; the card keeps its times.
    expect(harness.dashboard.loads, 2);
    expect(find.text('07:37'), findsOneWidget);
    expect(find.bySemanticsLabel('Memuat absensi'), findsNothing);

    reload.complete(_checkedOut);
    await tester.pumpAndSettle();
    expect(find.text('16:05'), findsOneWidget);
  });

  group('Stored snapshot while attendance loads', () {
    testWidgets('shows it at once, then the live data from the server', (
      tester,
    ) async {
      final live = Completer<AttendanceDashboardModel>();
      await _pumpHome(
        tester,
        load: () => live.future,
        stored: {_user.id: _dashboard},
        settle: false,
      );

      // No spinner: the snapshot stored on the device, at once.
      expect(find.bySemanticsLabel('Memuat absensi'), findsNothing);
      expect(find.text('Absensi, 22 Juli 2026'), findsOneWidget);
      expect(find.text('07:37'), findsOneWidget);

      // The server's answer replaces it as soon as it lands.
      live.complete(_checkedOut);
      await tester.pumpAndSettle();
      expect(find.text('07:37'), findsOneWidget);
      expect(find.text('16:05'), findsOneWidget);
    });

    testWidgets('holds its place, blank, while the snapshot is read', (
      tester,
    ) async {
      final read = Completer<void>();
      await _pumpHome(
        tester,
        load: () => Completer<AttendanceDashboardModel>().future,
        stored: {_user.id: _dashboard},
        storedRead: read,
        settle: false,
      );
      final card = find.byType(HomeOverviewCard);
      final height = tester.getSize(card).height;

      // Neither a spinner nor any attendance shown in the meantime: the kept
      // place is blank and out of reach of taps and screen readers.
      expect(find.bySemanticsLabel('Memuat absensi'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Absensi,')), findsNothing);
      expect(find.textContaining('Absensi,').hitTestable(), findsNothing);
      expect(
        tester
            .widget<Visibility>(
              find.ancestor(
                of: find.textContaining('Absensi,'),
                matching: find.byType(Visibility),
              ),
            )
            .visible,
        isFalse,
      );

      read.complete();
      await tester.pump();
      await tester.pump();

      // The snapshot takes exactly the place that was kept for it.
      expect(find.text('07:37'), findsOneWidget);
      expect(tester.getSize(card).height, height);
    });

    testWidgets('a snapshot from an earlier day is never shown as today', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        load: () => Completer<AttendanceDashboardModel>().future,
        stored: {_user.id: _dashboard},
        currentDate: const AsyncData('2026-07-23'),
        settle: false,
      );

      expect(find.text('Absensi, 23 Juli 2026'), findsOneWidget);
      expect(find.text('--:--'), findsNWidgets(2));
      expect(find.text('07:37'), findsNothing);
    });

    testWidgets('waits for the trusted date, holding its place blank', (
      tester,
    ) async {
      final dates = StreamController<String?>();
      addTearDown(dates.close);
      await _pumpHome(
        tester,
        load: () => Completer<AttendanceDashboardModel>().future,
        stored: {_user.id: _dashboard},
        currentDates: dates.stream,
        settle: false,
      );
      final card = find.byType(HomeOverviewCard);
      final height = tester.getSize(card).height;

      // The date is not known yet (the snapshot could be yesterday's), which
      // takes a few milliseconds as Home opens: nothing shown meanwhile, and
      // no spinner flashing just before the times.
      expect(find.bySemanticsLabel('Memuat absensi'), findsNothing);
      expect(find.textContaining('Absensi,').hitTestable(), findsNothing);
      expect(find.text('07:37'), findsNothing);

      dates.add('2026-07-23');
      await tester.pump();
      await tester.pump();
      expect(find.text('Absensi, 23 Juli 2026'), findsOneWidget);
      expect(find.text('--:--'), findsNWidgets(2));
      expect(find.text('07:37'), findsNothing);
      expect(tester.getSize(card).height, height);
    });

    testWidgets("only the signed-in user's snapshot is ever used", (
      tester,
    ) async {
      await _pumpHome(
        tester,
        load: () => Completer<AttendanceDashboardModel>().future,
        stored: {_user.id + 1: _dashboard},
        settle: false,
      );

      expect(find.bySemanticsLabel('Memuat absensi'), findsOneWidget);
      expect(find.text('07:37'), findsNothing);
    });

    testWidgets('a synced check-in updates the times without a spinner', (
      tester,
    ) async {
      final reload = Completer<AttendanceDashboardModel>();
      var calls = 0;
      final harness = await _pumpHome(
        tester,
        load: () => calls++ == 0 ? Future.value(_notCheckedIn) : reload.future,
      );
      expect(find.text('--:--'), findsNWidgets(2));

      // What the attendance queue does once a capture has synced.
      harness.container.invalidate(attendanceDashboardProvider);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.bySemanticsLabel('Memuat absensi'), findsNothing);
      expect(find.text('--:--'), findsNWidgets(2));

      reload.complete(_dashboard);
      await tester.pumpAndSettle();
      expect(find.text('07:37'), findsOneWidget);
      expect(find.text('--:--'), findsOneWidget);
    });
  });

  for (final viewport in [
    (width: 320.0, height: 568.0),
    (width: 320.0, height: 640.0),
    (width: 360.0, height: 640.0),
    (width: 393.0, height: 852.0),
    (width: 430.0, height: 932.0),
    (width: 768.0, height: 1024.0),
  ]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets(
        'fits ${viewport.width}x${viewport.height} at text scale $scale',
        (tester) async {
          await _pumpHome(
            tester,
            width: viewport.width,
            height: viewport.height,
            textScale: scale,
            user: _user.copyWith(
              name: 'Nadhira Amalia Putri dengan Nama yang Panjang',
              intern: _user.intern!.copyWith(
                division:
                    'Bagian Optimalisasi dan Pengembangan Operasional Regional',
              ),
            ),
          );
          expect(tester.takeException(), isNull);

          final logo = find.byWidgetPredicate(
            (widget) => widget is Image && widget.semanticLabel == 'AURA',
          );
          expect(tester.getSize(logo).height, lessThanOrEqualTo(48));

          // Menu is either one row of equal cards or one column — never 2 + 1.
          final menu = [
            for (final title in ['Profil', 'Absensi', 'Izin'])
              _menuRect(tester, title),
          ];
          final oneRow = menu.every(
            (rect) =>
                rect.top == menu.first.top && rect.height == menu.first.height,
          );
          final oneColumn = menu.every(
            (rect) =>
                rect.left == menu.first.left && rect.width == menu.first.width,
          );
          expect(oneRow || oneColumn, isTrue, reason: '$menu');

          // The building's visible art never reaches the logout button.
          final building = _asset('assets/images/home/ptpn_building.png');
          final buildingRect = tester.getRect(building.first);
          // The scene runs to the screen edge, with no hard cut-off.
          expect(buildingRect.right, closeTo(viewport.width, 0.5));
          expect(
            // Roofline: the artwork's top 116 of 730 rows are empty canvas.
            buildingRect.top + buildingRect.height * 116 / 730,
            greaterThanOrEqualTo(
              tester.getRect(find.byTooltip('Keluar')).bottom,
            ),
          );

          // Only the lawn edge tucks under the card; the greeting, however
          // long, ends above it.
          final cardTop = tester.getRect(find.byType(HomeOverviewCard)).top;
          expect(
            cardTop - buildingRect.top,
            greaterThanOrEqualTo(buildingRect.height * 0.8),
          );
          expect(
            tester.getRect(find.text('Nadhira')).bottom,
            lessThanOrEqualTo(cardTop - 16),
          );

          // Decoration never sizes the header: only its content column does.
          final header = find.byType(HomeHeader);
          expect(
            tester.getSize(header).height,
            tester
                .getSize(
                  find
                      .descendant(of: header, matching: find.byType(Column))
                      .first,
                )
                .height,
          );

          // Two clouds, on screen; the upper one sits in the logo row between
          // the logo and the logout button.
          final clouds = _asset('assets/images/home/cloud.png');
          expect(clouds, findsNWidgets(2));
          for (final cloud in tester.widgetList(clouds)) {
            final rect = tester.getRect(find.byWidget(cloud));
            expect(rect.left, greaterThanOrEqualTo(0), reason: '$rect');
            expect(rect.right, lessThanOrEqualTo(viewport.width));
          }
          final upperCloud = tester.getRect(clouds.first);
          final logoRect = tester.getRect(logo);
          final logoutRect = tester.getRect(find.byTooltip('Keluar'));
          expect(upperCloud.left, greaterThan(logoRect.right));
          expect(upperCloud.right, lessThan(logoutRect.left));
          // The visible cloud fills rows 219–768 of the 887-row canvas.
          final cloudTop = upperCloud.top + upperCloud.height * 219 / 887;
          final cloudBottom = upperCloud.top + upperCloud.height * 768 / 887;
          final logoRow = tester.getRect(
            find.ancestor(of: logo, matching: find.byType(Row)).first,
          );
          expect(
            (cloudTop + cloudBottom) / 2,
            inInclusiveRange(logoRow.top, logoRow.bottom),
          );
          // It stays above the greeting.
          expect(
            cloudBottom,
            lessThan(tester.getRect(find.text('Selamat datang,')).top),
          );

          // Every decorative layer ignores taps.
          for (final decor in [clouds, building]) {
            for (final element in decor.evaluate()) {
              final ignore = find.ancestor(
                of: find.byWidget(element.widget),
                matching: find.byType(IgnorePointer),
              );
              expect(tester.widget<IgnorePointer>(ignore.first).ignoring, true);
            }
          }

          // The building is tinted, except one untinted copy for the sign.
          expect(building, findsNWidgets(2));
          expect(
            find.ancestor(of: building, matching: find.byType(ColorFiltered)),
            findsOneWidget,
          );

          // Truncation depends on real glyph widths: the default test font
          // draws every glyph as a full em square, so check only with Roboto.
          for (final title in [
            if (Platform.environment['HOME_PREVIEW_FONT'] != null) ...[
              'Profil',
              'Absensi',
              'Izin',
            ],
          ]) {
            final paragraph = tester.renderObject<RenderParagraph>(
              find.text(title),
            );
            expect(paragraph.didExceedMaxLines, isFalse, reason: title);
          }

          // Capture the first screen the user sees, before scrolling.
          await _capturePreview(
            tester,
            'home_${viewport.width.toInt()}x${viewport.height.toInt()}'
            '@$scale',
          );
          await tester.ensureVisible(find.text('Tetap semangat!'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // At the end of the page the plantation spans the screen at its
          // own proportions, on the bottom edge, below the banner and never
          // over it.
          final page = _scrollToEnd(tester);
          await tester.pumpAndSettle();
          final plantation = tester.getRect(_plantation);
          expect(plantation.width, viewport.width);
          expect(
            plantation.height,
            closeTo(
              viewport.width / HomeArtwork.plantationPixels.aspectRatio,
              0.5,
            ),
          );
          expect(plantation.bottom, closeTo(viewport.height, 0.5));
          final contentEnd =
              tester.getRect(find.byType(HomeMotivationBanner)).bottom + 24;
          expect(plantation.top, greaterThanOrEqualTo(contentEnd - 0.01));
          // When the page scrolls, it follows the content directly: it never
          // adds more scrolling than its own height.
          if (page.maxScrollExtent > 0) {
            expect(plantation.top, closeTo(contentEnd, 0.01));
          }
          // Tall screens fit it all without scrolling.
          if (scale == 1 && viewport.height >= 932) {
            expect(page.maxScrollExtent, 0);
          }
          await _capturePreview(
            tester,
            'home_${viewport.width.toInt()}x${viewport.height.toInt()}'
            '@${scale}_end',
          );
        },
      );
    }
  }

  testWidgets('the plantation is decoration only', (tester) async {
    final harness = await _pumpHome(tester);
    expect(_plantation, findsOneWidget);
    expect(tester.widget<Image>(_plantation).excludeFromSemantics, isTrue);
    final ignore = find.ancestor(
      of: _plantation,
      matching: find.byType(IgnorePointer),
    );
    expect(tester.widget<IgnorePointer>(ignore.first).ignoring, isTrue);

    // Pulling down on it still refreshes, like anywhere else on the page.
    await tester.drag(_plantation, const Offset(0, 400), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(harness.dashboard.loads, 2);
    expect(tester.takeException(), isNull);
  });

  for (final device in [
    // Three-button navigation on a short phone.
    (name: 'buttons', width: 360.0, height: 640.0, top: 24.0, bottom: 48.0),
    // Gesture navigation, the size of a POCO F4 GT.
    (name: 'gestures', width: 393.0, height: 873.0, top: 33.0, bottom: 24.0),
  ]) {
    testWidgets(
      'the plantation runs under the navigation bar, the content clears it '
      '(${device.name})',
      (tester) async {
        const pixelRatio = bool.fromEnvironment('HOME_PREVIEW') ? 2.0 : 1.0;
        tester.view.padding = FakeViewPadding(
          top: device.top * pixelRatio,
          bottom: device.bottom * pixelRatio,
        );
        addTearDown(tester.view.resetPadding);
        await _pumpHome(tester, width: device.width, height: device.height);
        await _capturePreview(tester, 'home_insets_${device.name}');

        expect(
          tester.getRect(find.byTooltip('Keluar')).top,
          greaterThanOrEqualTo(device.top),
        );
        _scrollToEnd(tester);
        await tester.pumpAndSettle();
        final plantation = tester.getRect(_plantation);
        expect(plantation.bottom, closeTo(device.height, 0.5));
        expect(
          tester.getRect(find.byType(HomeMotivationBanner)).bottom,
          lessThanOrEqualTo(device.height - device.bottom),
        );
        await _capturePreview(tester, 'home_insets_${device.name}_end');
      },
    );
  }

  testWidgets(
    'taller screens give the header more room, shorter stay compact',
    (tester) async {
      await _pumpHome(tester, width: 393, height: 640);
      final short = tester.getRect(find.byType(HomeOverviewCard)).top;
      tester.view.physicalSize =
          const Size(393, 852) * tester.view.devicePixelRatio;
      await tester.pumpAndSettle();
      final tall = tester.getRect(find.byType(HomeOverviewCard)).top;
      expect(tall, greaterThan(short));
      // Growth is bounded: the header never stretches to fill the viewport.
      expect(tall - short, lessThanOrEqualTo(40));
    },
  );

  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('normal phone width $width keeps three cards in one row', (
      tester,
    ) async {
      await _pumpHome(tester, width: width);
      final profile = _menuRect(tester, 'Profil');
      final attendance = _menuRect(tester, 'Absensi');
      final leave = _menuRect(tester, 'Izin');
      expect(attendance.top, profile.top);
      expect(leave.top, profile.top);
      expect(attendance.height, profile.height);
      expect(leave.height, profile.height);
      expect(profile.right, lessThan(attendance.left));
    });
  }

  group('compact composition on narrow phones', () {
    const longUser = UserModel(
      id: 7,
      name: 'Nadhira Amalia Putri dengan Nama yang Panjang',
      role: 'intern',
      intern: InternModel(
        id: 2,
        nim: '8005312',
        status: 'active',
        division: 'Bagian Optimalisasi dan Pengembangan Operasional Regional',
        program: 'Program Magang',
        // The longest identifier name an administrator can set (30).
        serverIdentifierLabel: 'Nomor Registrasi Khusus Peserta',
      ),
    );

    for (final screen in [
      (width: 320.0, height: 568.0, compact: true),
      (width: 320.0, height: 640.0, compact: true),
      (width: 360.0, height: 640.0, compact: false),
      (width: 393.0, height: 852.0, compact: false),
    ]) {
      for (final (label, user) in [('normal', _user), ('long', longUser)]) {
        testWidgets(
          '${screen.width.toInt()}x${screen.height.toInt()} $label: avatar '
          'beside the details, times side by side, three cards across',
          (tester) async {
            await _pumpHome(
              tester,
              width: screen.width,
              height: screen.height,
              user: user,
            );
            final card = find.byType(HomeOverviewCard);

            // The avatar: a step smaller only on compact Home.
            final avatar = tester.getRect(
              find
                  .ancestor(
                    of: find.descendant(
                      of: card,
                      matching: find.byIcon(Icons.person),
                    ),
                    matching: find.byType(Container),
                  )
                  .first,
            );
            expect(avatar.width, screen.compact ? 56 : 72);
            final name = tester.getRect(find.text(user.name));
            expect(name.left, greaterThan(avatar.right));
            expect(name.top, lessThan(avatar.bottom));

            final checkIn = tester.getRect(find.text('Check In'));
            final checkOut = tester.getRect(find.text('Check Out'));
            // One row: they overlap vertically (the test font may wrap a
            // label, so their tops need not match).
            expect(checkOut.top, lessThan(checkIn.bottom));
            expect(checkOut.bottom, greaterThan(checkIn.top));
            expect(checkOut.left, greaterThan(checkIn.right));

            final menu = [
              for (final title in ['Profil', 'Absensi', 'Izin'])
                _menuRect(tester, title),
            ];
            for (final rect in menu) {
              expect(rect.top, menu.first.top);
              expect(rect.height, menu.first.height);
            }
            expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);

            // The menu titles are never cut short (only measurable with real
            // glyph widths).
            if (Platform.environment['HOME_PREVIEW_FONT'] != null) {
              for (final text in ['Profil', 'Absensi', 'Izin']) {
                expect(
                  tester
                      .renderObject<RenderParagraph>(find.text(text))
                      .didExceedMaxLines,
                  isFalse,
                  reason: text,
                );
              }
            }
            expect(tester.takeException(), isNull);

            final preview =
                'home_${screen.width.toInt()}x${screen.height.toInt()}'
                '_$label';
            await _capturePreview(tester, preview);
            _scrollToEnd(tester);
            await tester.pumpAndSettle();
            await _capturePreview(tester, '${preview}_end');
          },
        );
      }
    }

    for (final (width, scale) in [(320.0, 1.3), (393.0, 2.0)]) {
      testWidgets(
        'large text at ${width}dp falls back to one column of tiles',
        (tester) async {
          await _pumpHome(tester, width: width, textScale: scale);
          final profile = _menuRect(tester, 'Profil');
          final attendance = _menuRect(tester, 'Absensi');
          expect(attendance.left, profile.left);
          expect(attendance.width, profile.width);
          expect(attendance.top, greaterThan(profile.bottom));
          // Each tile ends in a chevron, so it reads as one action.
          expect(find.byIcon(Icons.chevron_right_rounded), findsNWidgets(3));
          await tester.ensureVisible(find.text('Izin'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Izin'));
          await tester.pumpAndSettle();
          expect(find.text('Destination ${RoutePaths.leave}'), findsOneWidget);
        },
      );
    }

    for (final screen in [
      (width: 320.0, scale: 1.0),
      (width: 320.0, scale: 2.0),
      (width: 360.0, scale: 1.0),
      (width: 393.0, scale: 1.0),
      (width: 393.0, scale: 2.0),
    ]) {
      testWidgets(
        'a long name and division keep to two lines each, ending in an '
        'ellipsis (${screen.width.toInt()}dp, text scale ${screen.scale})',
        (tester) async {
          await _pumpHome(
            tester,
            width: screen.width,
            textScale: screen.scale,
            user: longUser,
          );
          final card = find.byType(HomeOverviewCard);
          final texts = [
            longUser.name,
            // The longest identifier name, in full.
            'Nomor Registrasi Khusus Peserta: ${longUser.intern!.nim}',
            longUser.intern!.division!,
            longUser.intern!.program!,
          ];
          for (final text in texts) {
            final finder = find.descendant(of: card, matching: find.text(text));
            final paragraph = tester.widget<Text>(finder);
            expect(paragraph.maxLines, 2, reason: text);
            expect(paragraph.overflow, TextOverflow.ellipsis, reason: text);
            // Whatever the font, no more than two lines are laid out.
            final render = tester.renderObject<RenderParagraph>(finder);
            final lineHeight =
                render.text.style!.fontSize! *
                (render.text.style!.height ?? 1.3);
            expect(
              render.size.height,
              lessThanOrEqualTo(2 * lineHeight * screen.scale + 1),
              reason: text,
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('compact menu cards still navigate', (tester) async {
      await _pumpHome(tester, width: 320, height: 568);
      await tester.ensureVisible(find.text('Absensi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Absensi'));
      await tester.pumpAndSettle();
      expect(find.text('Destination ${RoutePaths.attendance}'), findsOneWidget);
    });
  });

  testWidgets('menu cards show their picture and title only', (tester) async {
    await _pumpHome(tester);
    for (final description in [
      'Lihat dan kelola informasi profil Anda',
      'Lakukan absensi kehadiran harian',
      'Ajukan izin, sakit, atau pulang cepat',
    ]) {
      expect(find.text(description), findsNothing);
    }
    // Each title sits centred under its picture.
    for (final title in ['Profil', 'Absensi', 'Izin']) {
      final card = _menuRect(tester, title);
      expect(
        tester.getCenter(find.text(title)).dx,
        closeTo(card.center.dx, 0.5),
      );
    }
  });

  testWidgets("check-in and check-out icons wear the calendar's disc", (
    tester,
  ) async {
    final harness = await _pumpHome(tester);
    final card = find.byType(HomeOverviewCard);
    Finder icon(IconData glyph) =>
        find.descendant(of: card, matching: find.byIcon(glyph));
    CircleAvatar disc(IconData glyph) => tester.widget<CircleAvatar>(
      find.ancestor(of: icon(glyph), matching: find.byType(CircleAvatar)),
    );
    const calendar = Icons.calendar_month_outlined;

    for (final glyph in [Icons.login_rounded, Icons.logout_rounded]) {
      // The same soft, see-through disc and light glyph as the calendar.
      expect(disc(glyph).backgroundColor, disc(calendar).backgroundColor);
      expect(
        tester.widget<Icon>(icon(glyph)).color,
        tester.widget<Icon>(icon(calendar)).color,
      );
      // Information, not a control: nothing to press, and pressing it does
      // nothing.
      for (final control in [InkWell, IconButton, ButtonStyleButton]) {
        expect(
          find.ancestor(of: icon(glyph), matching: find.byType(control)),
          findsNothing,
        );
      }
      await tester.tap(icon(glyph), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(
        harness.router.routerDelegate.currentConfiguration.uri.path,
        RoutePaths.home,
      );
    }
    // Sized to the two lines of time and label beside it, so larger than the
    // calendar's.
    expect(
      disc(Icons.login_rounded).radius,
      greaterThan(disc(calendar).radius!),
    );
  });

  testWidgets('check-out mirrors check-in with its icon trailing', (
    tester,
  ) async {
    await _pumpHome(tester);
    final card = find.byType(HomeOverviewCard);
    final checkInIcon = find.descendant(
      of: card,
      matching: find.byIcon(Icons.login_rounded),
    );
    final checkOutIcon = find.descendant(
      of: card,
      matching: find.byIcon(Icons.logout_rounded),
    );
    expect(
      tester.getRect(checkInIcon).right,
      lessThan(tester.getRect(find.text('07:37')).left),
    );
    expect(
      tester.getRect(checkOutIcon).left,
      greaterThan(tester.getRect(find.text('--:--')).right),
    );
  });

  testWidgets('keeps the system bars clear, like the launch screen', (
    tester,
  ) async {
    await _pumpHome(tester);
    final bars = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      ),
    );
    expect(bars.value, auraSystemBars);
  });

  group('Greeting', () {
    // The greeting line in the header (a one-word name is on the card too).
    Finder line(String text) =>
        find.descendant(of: find.byType(HomeHeader), matching: find.text(text));
    double greetingSize(WidgetTester tester, String text) =>
        tester.widget<Text>(line(text)).style!.fontSize!;
    RenderParagraph greeting(WidgetTester tester, String text) =>
        tester.renderObject<RenderParagraph>(line(text));
    // The header's own size on a screen this wide.
    double headerSize(double screen) =>
        ((screen - 2 * (screen < 360 ? 16 : 18)) * 0.072).clamp(22.0, 28.0);
    final testFont = Platform.environment['HOME_PREVIEW_FONT'] == null;

    testWidgets('greets by the short name; the card keeps the full one', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        user: _user.copyWith(name: 'Dr. Muhammad Al Fatih Ramadhan'),
      );
      expect(find.text('Selamat datang,'), findsOneWidget);
      expect(find.text('Al Fatih'), findsOneWidget);
      expect(find.text('Dr. Muhammad Al Fatih Ramadhan'), findsOneWidget);
    });

    testWidgets('without a usable name it greets neutrally', (tester) async {
      await _pumpHome(tester, user: _user.copyWith(name: ' - '));
      expect(find.text('Selamat datang!'), findsOneWidget);
      expect(find.text('Selamat datang,'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('always greets the account signed in now', (tester) async {
      final harness = await _pumpHome(tester);
      expect(find.text('Nadhira'), findsOneWidget);

      harness.auth.onAuthenticated(
        _user.copyWith(id: _user.id + 1, name: 'MUHAMMAD SATRIO'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Satrio'), findsOneWidget);
      expect(find.text('Nadhira'), findsNothing);
    });

    for (final screen in [320.0, 393.0, 430.0, 768.0]) {
      testWidgets('a name that fits keeps the header size (${screen}dp)', (
        tester,
      ) async {
        await _pumpHome(tester, width: screen);
        expect(greetingSize(tester, 'Nadhira'), headerSize(screen));
        expect(greeting(tester, 'Nadhira').didExceedMaxLines, isFalse);
      });
    }

    testWidgets('a longer name shrinks to fit its line, down to 20sp', (
      tester,
    ) async {
      // Too wide at the header size in the test font (every glyph a full
      // em), narrow enough at 20sp.
      await _pumpHome(tester, user: _user.copyWith(name: 'Kartikasari Putri'));
      final size = greetingSize(tester, 'Kartikasari');
      expect(greeting(tester, 'Kartikasari').didExceedMaxLines, isFalse);
      expect(size, inInclusiveRange(20, headerSize(390)));
      if (testFont) expect(size, lessThan(headerSize(390)));
      expect(tester.takeException(), isNull);
    });

    for (final screen in [320.0, 393.0]) {
      testWidgets(
        'a word too long even at 20sp ends in an ellipsis (${screen}dp)',
        (tester) async {
          const word = 'Ijatsurijatinikuntonijatsurijatinikunton';
          await _pumpHome(
            tester,
            width: screen,
            user: _user.copyWith(name: word),
          );
          expect(greetingSize(tester, word), 20);
          expect(greeting(tester, word).didExceedMaxLines, isTrue);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('large system text keeps it on one line', (tester) async {
      await _pumpHome(
        tester,
        width: 360,
        textScale: 2,
        user: _user.copyWith(name: 'Reno Kurniawan'),
      );
      expect(greetingSize(tester, 'Reno'), headerSize(360));
      expect(greeting(tester, 'Reno').didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('Pictures', () {
    setUp(_clearImages);
    tearDown(_clearImages);

    for (final (width, textScale) in [
      (320.0, 1.0),
      (390.0, 1.0),
      (430.0, 2.0),
      (768.0, 1.0),
    ]) {
      testWidgets('prepared during startup, all show in the first frame '
          '(${width}dp, text x$textScale)', (tester) async {
        await _prepareArtwork(tester, width: width);
        await _pumpHome(
          tester,
          width: width,
          textScale: textScale,
          settle: false,
        );

        final pictures = tester.widgetList<RawImage>(_pictures).toList();
        // The building twice (tinted, and its sign), two clouds, the logo,
        // three menu pictures and the plantation.
        expect(pictures, hasLength(9));
        for (final picture in pictures) {
          expect(picture.image, isNotNull);
        }
        // Already decoded, so nothing fades in.
        expect(_fades, findsNothing);
      });
    }

    testWidgets('a picture still loading when Home opens fades in', (
      tester,
    ) async {
      await _pumpHome(tester, settle: false);
      expect(_fades, findsNWidgets(9));
      for (final fade in tester.widgetList<AnimatedOpacity>(_fades)) {
        expect(fade.opacity, 0);
      }

      await tester.runAsync(
        () => HomeArtwork.precache(tester.element(find.byType(HomeHeader))),
      );
      await tester.pump();
      for (final fade in tester.widgetList<AnimatedOpacity>(_fades)) {
        expect(fade.opacity, 1);
      }
      await tester.pumpAndSettle();
      for (final picture in tester.widgetList<RawImage>(_pictures)) {
        expect(picture.image, isNotNull);
      }
    });
  });
}

/// The plantation along the bottom of Home.
final _plantation = _asset('assets/images/home/plantation.png');

/// Scrolls Home to the end of its page, returning the page's position.
ScrollPosition _scrollToEnd(WidgetTester tester) {
  final position = tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
  position.jumpTo(position.maxScrollExtent);
  return position;
}

/// Home's bundled pictures, as painted.
final _pictures = find.descendant(
  of: find.byType(HomeScreen),
  matching: find.byType(RawImage),
);

/// Fade-ins wrapped around Home's pictures.
final _fades = find.descendant(
  of: find.byType(Image),
  matching: find.byType(AnimatedOpacity),
);

void _clearImages() => imageCache
  ..clear()
  ..clearLiveImages();

/// Decodes Home's pictures as startup does, for a screen [width] wide, before
/// Home is shown.
Future<void> _prepareArtwork(
  WidgetTester tester, {
  required double width,
}) async {
  const pixelRatio = bool.fromEnvironment('HOME_PREVIEW') ? 2.0 : 1.0;
  tester.view.physicalSize = Size(width * pixelRatio, 1000 * pixelRatio);
  tester.view.devicePixelRatio = pixelRatio;
  const screen = ValueKey('startup');
  await tester.pumpWidget(const MaterialApp(home: SizedBox(key: screen)));
  final context = tester.element(find.byKey(screen));
  await tester.runAsync(() => HomeArtwork.precache(context));
}
