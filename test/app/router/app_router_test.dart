import 'dart:async';

import 'package:aura_mobile/app/bootstrap/bootstrap_gate.dart';
import 'package:aura_mobile/app/bootstrap/offline_bootstrap_provider.dart';
import 'package:aura_mobile/app/router/app_router.dart';
import 'package:aura_mobile/app/router/routes.dart';
import 'package:aura_mobile/app/splash_page.dart';
import 'package:aura_mobile/app/startup_view.dart';
import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/features/attendance/data/attendance_providers.dart';
import 'package:aura_mobile/features/attendance/data/local/offline_providers.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_dashboard_notifier.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/attendance_queue_controller.dart';
import 'package:aura_mobile/features/attendance/presentation/providers/trusted_attendance_date_provider.dart';
import 'package:aura_mobile/features/auth/data/auth_providers.dart';
import 'package:aura_mobile/features/auth/data/models/university_model.dart';
import 'package:aura_mobile/features/auth/data/models/user_model.dart';
import 'package:aura_mobile/features/auth/presentation/providers/auth_notifier.dart';
import 'package:aura_mobile/features/auth/presentation/providers/university_providers.dart';
import 'package:aura_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:aura_mobile/features/home/presentation/screens/home_screen.dart';
import 'package:aura_mobile/features/leave/presentation/screens/leave_landing_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../startup_test_support.dart';

// Startup routing, end to end through the real router, AuthNotifier,
// OfflineBootstrap, SplashPage and BootstrapGate, wired as AuraApp wires
// them. Only the I/O edges (auth repository, attendance repository, on-device
// caches) and the destination screens' own data are faked.

const _sessionFailed = 'Gagal memuat sesi';
const _bootstrapFailed = 'Gagal menyiapkan data offline';
const _retry = 'Coba Lagi';

/// A second intern, for switching accounts on the same device.
const _otherUser = UserModel(id: 8, name: 'Intern Dua', role: 'intern');

/// The startup progress bar: shown once startup runs past half a second, or
/// at once while a retry runs.
final _progressBar = find.byType(LinearProgressIndicator);

/// The bootstrap gate is holding the app (whether or not it shows anything).
final _holding = find.byType(StartupOverlay);

/// The tap-blocking barrier of the gate.
final _barrier = find.descendant(
  of: _holding,
  matching: find.byType(ModalBarrier),
);

/// The gate's visible card (it always carries the AURA logo).
final _overlayCard = find.descendant(
  of: _holding,
  matching: find.byType(Image),
);

/// The Leave entry of Home's menu.
final _leaveMenu = find.text('Izin');

/// Home's own dashboard card, kept off the network: the attendance repository
/// then only sees the bootstrap's requests.
class _StubDashboard extends AttendanceDashboardNotifier {
  @override
  Future<AttendanceDashboardModel> build() async => startupDashboard;
}

class _App {
  _App(this.container, this.visited);

  final ProviderContainer container;

  /// Every location the router committed to, in order, from the first frame.
  final List<String> visited;

  String get location => container
      .read(routerProvider)
      .routerDelegate
      .currentConfiguration
      .uri
      .path;
}

/// Pumps the app shell the way `AuraApp` wires it: a [ProviderScope] around a
/// [MaterialApp.router] driven by [routerProvider], with the [BootstrapGate]
/// over its navigator.
Future<_App> _pumpApp(
  WidgetTester tester, {
  required FakeAuthRepository auth,
  FakeAttendanceRepository? attendance,
  StartupCaches? caches,
  Duration? Function(int retryCount, Object error)? retry,
}) async {
  // A phone, so Home's menu is on screen.
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final visited = <String>[];
  final data = caches ?? emptyStartupCaches();
  var listening = false;
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      retry: retry ?? (_, _) => null,
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        attendanceRepositoryProvider.overrideWithValue(
          attendance ?? FakeAttendanceRepository(),
        ),
        dashboardCacheStoreProvider.overrideWith((ref) async => data.dashboard),
        officeConfigCacheStoreProvider.overrideWith(
          (ref) async => data.offices,
        ),
        // Destination screens' own data.
        universitiesProvider.overrideWith((ref) async => const <University>[]),
        attendanceDashboardProvider.overrideWith(_StubDashboard.new),
        pendingAttendanceCountProvider.overrideWith((ref) => 0),
        trustedAttendanceDateProvider.overrideWithValue(
          const AsyncData('2026-07-22'),
        ),
      ],
      child: Consumer(
        builder: (context, ref, _) {
          final router = ref.watch(routerProvider);
          if (!listening) {
            listening = true;
            router.routerDelegate.addListener(
              () => visited.add(
                router.routerDelegate.currentConfiguration.uri.path,
              ),
            );
          }
          return MaterialApp.router(
            routerConfig: router,
            builder: (context, child) => BootstrapGate(child: child!),
          );
        },
      ),
    ),
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  );
  return _App(container, visited);
}

/// Advances past async resolution, route transitions and the overlay's
/// half-second reveal. Spinners never let `pumpAndSettle` settle, so time is
/// advanced explicitly.
Future<void> _advance(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Taps Home's Leave entry and reports whether it opened the Leave page.
Future<bool> _openLeave(WidgetTester tester) async {
  expect(_leaveMenu, findsOneWidget);
  // Scrolling does not go through the gate, so it works either way; the tap
  // is what must be blocked while the app is held.
  await tester.ensureVisible(_leaveMenu);
  await tester.pump();
  await tester.tap(_leaveMenu, warnIfMissed: false);
  await _advance(tester);
  // Home pushes the page (the router's base location stays Home).
  return find.byType(LeaveLandingScreen).evaluate().isNotEmpty;
}

void main() {
  group('Startup routing', () {
    testWidgets('no stored token lands on login without touching bootstrap', (
      tester,
    ) async {
      final attendance = FakeAttendanceRepository();
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(),
        attendance: attendance,
      );
      await _advance(tester);

      expect(app.location, RoutePaths.login);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(_holding, findsNothing);
      expect(attendance.dashboardCalls, 0);
      expect(attendance.locationsCalls, 0);
    });

    testWidgets('an expired session (401) is cleared and lands on login', (
      tester,
    ) async {
      final auth = FakeAuthRepository(
        token: 'expired-token',
        meResult: Failure(const UnauthorizedException()),
        cached: startupUser,
      );
      final app = await _pumpApp(tester, auth: auth);
      await _advance(tester);

      expect(app.location, RoutePaths.login);
      expect(auth.loggedOut, isTrue);
      expect(_holding, findsNothing);
    });

    testWidgets('a profile update on Home does not re-run the bootstrap', (
      tester,
    ) async {
      final attendance = FakeAttendanceRepository();
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(token: 'valid-token'),
        attendance: attendance,
        caches: warmStartupCaches(),
      );
      await _advance(tester);
      expect(app.location, RoutePaths.home);

      // What the contact/avatar edit flows do after a successful save.
      app.container
          .read(authProvider.notifier)
          .updateUser(startupUser.copyWith(name: 'Intern Diperbarui'));
      await tester.pump();

      expect(_holding, findsNothing);
      await _advance(tester);
      expect(app.location, RoutePaths.home);
      expect(attendance.dashboardCalls, 0);
    });
  });

  group('Prepared data (the usual start)', () {
    testWidgets('a valid session goes to Home with no overlay at any point', (
      tester,
    ) async {
      final attendance = FakeAttendanceRepository();
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(token: 'valid-token'),
        attendance: attendance,
        caches: warmStartupCaches(),
      );

      // Frame by frame through the whole start: the card never appears.
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(_overlayCard, findsNothing, reason: 'at ${i * 50}ms');
      }
      expect(app.location, RoutePaths.home);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_holding, findsNothing);
      expect(attendance.dashboardCalls, 0);
      expect(attendance.locationsCalls, 0);
      // And Home answers straight away.
      expect(await _openLeave(tester), isTrue);
    });

    testWidgets('offline, the cached user and data restore with no overlay', (
      tester,
    ) async {
      final attendance = FakeAttendanceRepository();
      final auth = FakeAuthRepository(
        token: 'valid-token',
        meResult: Failure(const NetworkException()),
        cached: startupUser,
      );
      final app = await _pumpApp(
        tester,
        auth: auth,
        attendance: attendance,
        caches: warmStartupCaches(),
      );
      await _advance(tester);

      expect(app.location, RoutePaths.home);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_holding, findsNothing);
      expect(auth.loggedOut, isFalse);
      expect(attendance.dashboardCalls, 0);
      expect(attendance.locationsCalls, 0);
    });
  });

  group('Offline bootstrap gate', () {
    testWidgets(
      'a fresh login shows Home held behind the overlay until ready',
      (tester) async {
        final attendance = FakeAttendanceRepository()..gate = Completer();
        final caches = emptyStartupCaches();
        final app = await _pumpApp(
          tester,
          auth: FakeAuthRepository(),
          attendance: attendance,
          caches: caches,
        );
        await _advance(tester);
        expect(app.location, RoutePaths.login);

        // What LoginNotifier does after a successful POST /auth/login.
        app.container.read(authProvider.notifier).onAuthenticated(startupUser);
        await tester.pump();
        // Held from the first frame after sign-in.
        expect(_barrier, findsOneWidget);

        await _advance(tester);
        // Home is there, dimmed behind the loading card; no other page.
        expect(app.location, RoutePaths.home);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(_overlayCard, findsOneWidget);
        expect(
          find.descendant(of: _holding, matching: _progressBar),
          findsOneWidget,
        );
        expect(find.text(_bootstrapFailed), findsNothing);
        expect(app.visited.toSet(), {
          RoutePaths.splash,
          RoutePaths.login,
          RoutePaths.home,
        });
        // Both halves are fetched at once.
        expect(attendance.dashboardCalls, 1);
        expect(attendance.locationsCalls, 1);

        attendance.gate!.complete();
        await _advance(tester);

        expect(_holding, findsNothing);
        expect(caches.dashboard.byUser[startupUser.id], startupDashboard);
        expect(caches.offices.initialized, isTrue);
        expect(await _openLeave(tester), isTrue);
      },
    );

    testWidgets('taps are blocked before the overlay becomes visible', (
      tester,
    ) async {
      final attendance = FakeAttendanceRepository()..gate = Completer();
      final auth = FakeAuthRepository();
      final app = await _pumpApp(tester, auth: auth, attendance: attendance);
      await _advance(tester);

      app.container.read(authProvider.notifier).onAuthenticated(startupUser);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Home is fully in, the overlay not yet visible, but Home is held.
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_overlayCard, findsNothing);
      expect(_barrier, findsOneWidget);

      // Home's sign-out button acts directly (no navigation for the router to
      // refuse), so only the gate's barrier can stop it.
      await tester.tap(find.byTooltip('Keluar'), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 50));
      expect(auth.loggedOut, isFalse);
      expect(app.location, RoutePaths.home);

      // Home's menu: held by the gate (and refused by the router as well).
      await tester.ensureVisible(_leaveMenu);
      await tester.pump();
      await tester.tap(_leaveMenu, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
      // Still within the first half-second: nothing showed, nothing opened.
      expect(_overlayCard, findsNothing);
      expect(app.location, RoutePaths.home);
      expect(find.byType(LeaveLandingScreen), findsNothing);

      attendance.gate!.complete();
      await _advance(tester);
      expect(await _openLeave(tester), isTrue);
    });

    testWidgets('a cold start without prepared data holds Home the same way', (
      tester,
    ) async {
      final attendance = FakeAttendanceRepository()..gate = Completer();
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(token: 'valid-token'),
        attendance: attendance,
      );
      await _advance(tester);

      expect(app.location, RoutePaths.home);
      expect(_overlayCard, findsOneWidget);
      expect(await _openLeave(tester), isFalse);

      attendance.gate!.complete();
      await _advance(tester);
      expect(_holding, findsNothing);
      expect(await _openLeave(tester), isTrue);
    });

    testWidgets('no feature page can be opened before the data is ready', (
      tester,
    ) async {
      final attendance = FakeAttendanceRepository()..gate = Completer();
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(token: 'valid-token'),
        attendance: attendance,
      );
      await _advance(tester);

      // Navigation that does not come from a tap (e.g. a stray deep link).
      app.container.read(routerProvider).go(RoutePaths.leave);
      await _advance(tester);
      expect(app.location, RoutePaths.home);
      expect(find.byType(LeaveLandingScreen), findsNothing);

      attendance.gate!.complete();
      await _advance(tester);
      app.container.read(routerProvider).go(RoutePaths.leave);
      await _advance(tester);
      expect(app.location, RoutePaths.leave);
    });

    testWidgets('offline without prepared data, the failure shows over Home', (
      tester,
    ) async {
      final attendance = FakeAttendanceRepository()
        ..dashboardResult = Failure(const NetworkException());
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(
          token: 'valid-token',
          meResult: Failure(const NetworkException()),
          cached: startupUser,
        ),
        attendance: attendance,
      );
      await _advance(tester);

      expect(app.location, RoutePaths.home);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text(_bootstrapFailed), findsOneWidget);
      expect(find.text(_retry), findsOneWidget);
      expect(await _openLeave(tester), isFalse);
    });

    testWidgets(
      'switching accounts holds the new user until their data is in',
      (tester) async {
        final attendance = FakeAttendanceRepository();
        final caches = warmStartupCaches();
        final app = await _pumpApp(
          tester,
          auth: FakeAuthRepository(token: 'valid-token'),
          attendance: attendance,
          caches: caches,
        );
        await _advance(tester);
        expect(app.location, RoutePaths.home);
        expect(_holding, findsNothing);

        await app.container.read(authProvider.notifier).logout();
        await _advance(tester);
        expect(app.location, RoutePaths.login);

        // The first user's readiness must not carry over to the second.
        attendance.gate = Completer();
        app.container.read(authProvider.notifier).onAuthenticated(_otherUser);
        await tester.pump();
        expect(_barrier, findsOneWidget);
        expect(
          isOfflineBootstrapReady(
            app.container.read(offlineBootstrapProvider),
            userId: _otherUser.id,
          ),
          isFalse,
        );

        await _advance(tester);
        expect(app.location, RoutePaths.home);
        expect(_overlayCard, findsOneWidget);
        expect(await _openLeave(tester), isFalse);

        attendance.gate!.complete();
        await _advance(tester);
        expect(_holding, findsNothing);
        expect(caches.dashboard.byUser[_otherUser.id], startupDashboard);
        expect(await _openLeave(tester), isTrue);
      },
    );
  });

  group('Offline bootstrap retry', () {
    testWidgets('a failure shows in place; retrying shows progress once, then '
        'releases Home', (tester) async {
      final attendance = FakeAttendanceRepository()
        ..dashboardResult = Failure(const NetworkException());
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(token: 'valid-token'),
        attendance: attendance,
      );
      await _advance(tester);

      expect(app.location, RoutePaths.home);
      expect(find.text(_bootstrapFailed), findsOneWidget);
      expect(attendance.dashboardCalls, 1);
      // The offices half succeeded and was kept.
      expect(attendance.locationsCalls, 1);

      // Connectivity is back; the retry is held in flight. Two taps land
      // before the next frame (an impatient double tap).
      attendance
        ..dashboardResult = const Success(startupDashboard)
        ..gate = Completer();
      await tester.tap(find.text(_retry));
      await tester.tap(find.text(_retry), warnIfMissed: false);
      await tester.pump();

      // Progress at once: the user is knowingly waiting on the retry.
      expect(find.text(_bootstrapFailed), findsNothing);
      expect(find.text(_retry), findsNothing);
      expect(
        find.descendant(of: _holding, matching: _progressBar),
        findsOneWidget,
      );
      expect(attendance.dashboardCalls, 2, reason: 'one retry, not two');
      expect(attendance.locationsCalls, 1, reason: 'offices already stored');

      attendance.gate!.complete();
      await _advance(tester);

      expect(_holding, findsNothing);
      expect(app.location, RoutePaths.home);
      expect(await _openLeave(tester), isTrue);
    });

    testWidgets('automatic retries show progress, not a flashing failure', (
      tester,
    ) async {
      final attendance = FakeAttendanceRepository()
        ..dashboardResult = Failure(const NetworkException());
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(),
        attendance: attendance,
        retry: appRetryPolicy,
      );
      await _advance(tester);
      expect(app.location, RoutePaths.login);

      // A fresh login while the backend is unreachable.
      app.container.read(authProvider.notifier).onAuthenticated(startupUser);
      await tester.pump();
      await tester.pump();

      // First attempt failed; retries 1 (300ms) and 2 (600ms) are pending.
      expect(attendance.dashboardCalls, 1);
      expect(
        find.descendant(of: _holding, matching: _progressBar),
        findsOneWidget,
      );
      expect(find.text(_bootstrapFailed), findsNothing);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(attendance.dashboardCalls, 2);
      expect(find.text(_bootstrapFailed), findsNothing);

      await tester.pump(const Duration(milliseconds: 600));
      await _advance(tester);

      // Retries exhausted: a stable, actionable failure over Home.
      expect(attendance.dashboardCalls, 3);
      expect(app.location, RoutePaths.home);
      expect(find.text(_bootstrapFailed), findsOneWidget);
      expect(find.text(_retry), findsOneWidget);
    });
  });

  group('Session restore failure', () {
    testWidgets(
      'a storage failure offers a retry on the splash, keeping credentials',
      (tester) async {
        final auth = FakeAuthRepository(token: 'valid-token', tokenFailures: 1);
        final app = await _pumpApp(
          tester,
          auth: auth,
          caches: warmStartupCaches(),
        );
        await _advance(tester);

        // Not treated as signed out, nothing deleted, no endless wait.
        expect(app.location, RoutePaths.splash);
        expect(app.visited, isNot(contains(RoutePaths.login)));
        expect(auth.loggedOut, isFalse);
        expect(auth.token, 'valid-token');
        expect(find.text(_sessionFailed), findsOneWidget);
        expect(_progressBar, findsNothing);
        expect(_holding, findsNothing);

        // Retry: progress at once while the session resolves, then the app.
        auth.tokenGate = Completer();
        await tester.tap(find.text(_retry));
        await tester.pump();
        await tester.pump();

        expect(find.text(_sessionFailed), findsNothing);
        expect(_progressBar, findsOneWidget);

        auth.tokenGate!.complete();
        await _advance(tester);

        expect(auth.tokenReads, 2);
        expect(app.location, RoutePaths.home);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(_holding, findsNothing);
      },
    );

    testWidgets('automatic retries keep the progress, then offer recovery', (
      tester,
    ) async {
      final auth = FakeAuthRepository(token: 'valid-token', tokenFailures: 3);
      final app = await _pumpApp(tester, auth: auth, retry: appRetryPolicy);
      await tester.pump();
      await tester.pump();

      expect(auth.tokenReads, 1);
      expect(find.text(_sessionFailed), findsNothing);
      expect(_progressBar, findsOneWidget);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(auth.tokenReads, 2);
      expect(find.text(_sessionFailed), findsNothing);

      await tester.pump(const Duration(milliseconds: 600));
      await _advance(tester);

      expect(auth.tokenReads, 3);
      expect(app.location, RoutePaths.splash);
      expect(find.text(_sessionFailed), findsOneWidget);
      expect(find.text(_retry), findsOneWidget);
      expect(auth.loggedOut, isFalse);
    });
  });

  group('Startup transitions', () {
    testWidgets('leaving the splash is a quick cross-fade, without a slide', (
      tester,
    ) async {
      final app = await _pumpApp(tester, auth: FakeAuthRepository());
      // No stored token: the session resolves and Login starts to come in.
      await tester.pump();
      await tester.pump();
      expect(app.location, RoutePaths.login);
      await tester.pump(const Duration(milliseconds: 100));

      // Half-way: Login fades in over the splash, in place.
      expect(find.byType(SplashPage), findsOneWidget);
      expect(tester.getTopLeft(find.byType(LoginScreen)), Offset.zero);
      final fades = tester.widgetList<FadeTransition>(
        find.ancestor(
          of: find.byType(LoginScreen),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(
        fades.any((fade) => fade.opacity.value > 0 && fade.opacity.value < 1),
        isTrue,
      );

      // Done after 200ms, where the platform push would still be running.
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump();
      expect(find.byType(SplashPage), findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets(
      'Home still moves out with the platform transition for a menu',
      (tester) async {
        final app = await _pumpApp(
          tester,
          auth: FakeAuthRepository(token: 'valid-token'),
          caches: warmStartupCaches(),
        );
        await _advance(tester);
        expect(app.location, RoutePaths.home);
        expect(tester.getTopLeft(find.byType(HomeScreen)).dx, 0);

        // As the menu does: push a feature page on top of Home.
        unawaited(app.container.read(routerProvider).push(RoutePaths.leave));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        // Covered mid-way, Home slides out as it did as a plain MaterialPage.
        expect(tester.getTopLeft(find.byType(HomeScreen)).dx, lessThan(0));

        await _advance(tester);
        expect(find.byType(LeaveLandingScreen), findsOneWidget);
      },
    );
  });
}
