import 'dart:async';

import 'package:aura_mobile/app/bootstrap/bootstrap_page.dart';
import 'package:aura_mobile/app/router/app_router.dart';
import 'package:aura_mobile/app/router/routes.dart';
import 'package:aura_mobile/app/splash_page.dart';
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
// OfflineBootstrap, SplashPage and BootstrapPage. Only the I/O edges (auth
// repository, attendance repository, on-device caches) and the destination
// screens' own data are faked.

/// The startup progress bar: shown once startup runs past half a second, or
/// at once while a retry runs.
final _progressBar = find.byType(LinearProgressIndicator);
const _bootstrapFailed = 'Gagal menyiapkan data offline';
const _sessionFailed = 'Gagal memuat sesi';
const _retry = 'Coba Lagi';

/// Home's own dashboard card, kept off the network.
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
/// [MaterialApp.router] driven by [routerProvider].
Future<_App> _pumpApp(
  WidgetTester tester, {
  required FakeAuthRepository auth,
  FakeAttendanceRepository? attendance,
  StartupCaches? caches,
  Duration? Function(int retryCount, Object error)? retry,
}) async {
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
          return MaterialApp.router(routerConfig: router);
        },
      ),
    ),
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  );
  return _App(container, visited);
}

/// Advances past async resolution and route transitions. Spinners never let
/// `pumpAndSettle` settle, so time is advanced explicitly.
Future<void> _advance(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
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
      expect(attendance.dashboardCalls, 0);
      expect(attendance.locationsCalls, 0);
    });

    testWidgets('a valid session with prepared data goes straight to Home', (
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
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(app.visited, isNot(contains(RoutePaths.bootstrap)));
      expect(attendance.dashboardCalls, 0);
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
    });

    testWidgets(
      'an offline cold start restores the cached user and data, no network',
      (tester) async {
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
        expect(auth.loggedOut, isFalse);
        expect(attendance.dashboardCalls, 0);
        expect(attendance.locationsCalls, 0);
      },
    );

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
      final visitedBefore = app.visited.length;

      // What the contact/avatar edit flows do after a successful save.
      app.container
          .read(authProvider.notifier)
          .updateUser(startupUser.copyWith(name: 'Intern Diperbarui'));
      await _advance(tester);

      expect(app.location, RoutePaths.home);
      expect(
        app.visited.skip(visitedBefore),
        isNot(contains(RoutePaths.bootstrap)),
      );
      expect(attendance.dashboardCalls, 0);
    });
  });

  group('Offline bootstrap gating (issue #1)', () {
    testWidgets('cold start keeps the splash up until preparation completes', (
      tester,
    ) async {
      final attendance = FakeAttendanceRepository()..gate = Completer();
      final caches = emptyStartupCaches();
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(token: 'valid-token'),
        attendance: attendance,
        caches: caches,
      );
      await _advance(tester);

      // Bootstrap in flight: never Home, and no second loading page either.
      expect(attendance.dashboardCalls, 1);
      expect(app.visited, isNot(contains(RoutePaths.home)));
      expect(app.location, RoutePaths.splash);
      expect(_progressBar, findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);

      attendance.gate!.complete();
      await _advance(tester);

      expect(app.location, RoutePaths.home);
      expect(app.visited, isNot(contains(RoutePaths.bootstrap)));
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(caches.dashboard.byUser[startupUser.id], startupDashboard);
      expect(caches.offices.initialized, isTrue);
    });

    testWidgets(
      'a fresh login holds on the bootstrap page until preparation completes',
      (tester) async {
        final attendance = FakeAttendanceRepository()..gate = Completer();
        final app = await _pumpApp(
          tester,
          auth: FakeAuthRepository(),
          attendance: attendance,
        );
        await _advance(tester);
        expect(app.location, RoutePaths.login);

        // What LoginNotifier does after a successful POST /auth/login.
        app.container.read(authProvider.notifier).onAuthenticated(startupUser);
        await _advance(tester);

        expect(app.visited, isNot(contains(RoutePaths.home)));
        expect(app.location, RoutePaths.bootstrap);
        expect(find.byType(BootstrapPage), findsOneWidget);
        expect(_progressBar, findsOneWidget);
        expect(find.text(_bootstrapFailed), findsNothing);

        attendance.gate!.complete();
        await _advance(tester);

        expect(app.location, RoutePaths.home);
        expect(find.byType(HomeScreen), findsOneWidget);
      },
    );

    testWidgets(
      'a failing bootstrap is reported without passing through Home',
      (tester) async {
        final attendance = FakeAttendanceRepository()
          ..dashboardResult = Failure(const NetworkException());
        final app = await _pumpApp(
          tester,
          auth: FakeAuthRepository(token: 'valid-token'),
          attendance: attendance,
        );
        await _advance(tester);

        expect(app.visited, isNot(contains(RoutePaths.home)));
        expect(app.location, RoutePaths.bootstrap);
        expect(find.text(_bootstrapFailed), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
      },
    );
  });

  group('Offline bootstrap retry (issue #2)', () {
    testWidgets(
      'a failed bootstrap shows retry; retrying shows progress once, then Home',
      (tester) async {
        final attendance = FakeAttendanceRepository()
          ..dashboardResult = Failure(const NetworkException());
        final app = await _pumpApp(
          tester,
          auth: FakeAuthRepository(token: 'valid-token'),
          attendance: attendance,
        );
        await _advance(tester);

        expect(app.location, RoutePaths.bootstrap);
        expect(find.text(_bootstrapFailed), findsOneWidget);
        expect(attendance.dashboardCalls, 1);

        // Connectivity is back; the retry is held in flight. Two taps land
        // before the next frame (an impatient double tap).
        attendance
          ..dashboardResult = const Success(startupDashboard)
          ..gate = Completer();
        await tester.tap(find.text(_retry));
        await tester.tap(find.text(_retry), warnIfMissed: false);
        await tester.pump();

        // Progress at once: the user is knowingly waiting on the retry.
        expect(find.byType(BootstrapPage), findsOneWidget);
        expect(_progressBar, findsOneWidget);
        expect(find.text(_bootstrapFailed), findsNothing);
        expect(find.text(_retry), findsNothing);
        expect(attendance.dashboardCalls, 2, reason: 'one retry, not two');

        attendance.gate!.complete();
        await _advance(tester);

        expect(app.location, RoutePaths.home);
        expect(find.byType(HomeScreen), findsOneWidget);
      },
    );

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
      expect(app.location, RoutePaths.bootstrap);
      expect(_progressBar, findsOneWidget);
      expect(find.text(_bootstrapFailed), findsNothing);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(attendance.dashboardCalls, 2);
      expect(find.text(_bootstrapFailed), findsNothing);

      await tester.pump(const Duration(milliseconds: 600));
      await _advance(tester);

      // Retries exhausted: a stable, actionable failure.
      expect(attendance.dashboardCalls, 3);
      expect(find.text(_bootstrapFailed), findsOneWidget);
      expect(find.text(_retry), findsOneWidget);
    });
  });

  group('Session restore failure (issue #3)', () {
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

        // Not treated as signed out, nothing deleted, no endless spinner.
        expect(app.location, RoutePaths.splash);
        expect(app.visited, isNot(contains(RoutePaths.login)));
        expect(auth.loggedOut, isFalse);
        expect(auth.token, 'valid-token');
        expect(find.text(_sessionFailed), findsOneWidget);
        expect(_progressBar, findsNothing);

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
      },
    );

    testWidgets('automatic retries keep the spinner, then offer recovery', (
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
