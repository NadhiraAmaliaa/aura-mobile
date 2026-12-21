import 'dart:async';

import 'package:aura_mobile/app/bootstrap/offline_bootstrap_provider.dart';
import 'package:aura_mobile/app/router/app_router.dart';
import 'package:aura_mobile/app/router/routes.dart';
import 'package:aura_mobile/app/splash_page.dart';
import 'package:aura_mobile/app/startup_view.dart';
import 'package:aura_mobile/core/error/app_exception.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/core/providers/core_providers.dart';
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
// OfflineBootstrap and SplashPage, wired as AuraApp wires them. Only the I/O
// edges (auth repository, attendance repository, on-device caches) and the
// destination screens' own data are faked.

const _sessionFailed = 'Gagal memuat sesi';
const _sessionExpired = 'Sesi Anda telah berakhir. Silakan masuk kembali.';
const _bootstrapFailed = 'Gagal menyiapkan data offline';
const _retry = 'Coba Lagi';

/// A second intern, for switching accounts on the same device.
const _otherUser = UserModel(id: 8, name: 'Intern Dua', role: 'intern');

/// The Leave entry of Home's menu.
final _leaveMenu = find.text('Izin');

/// Any progress indicator on the splash: there must never be one while it
/// simply waits.
final _splashProgress = find.descendant(
  of: find.byType(SplashPage),
  matching: find.byWidgetPredicate((widget) => widget is ProgressIndicator),
);

/// The failure page's retry button, turned into a spinner while it runs.
final _busyRetry = find.descendant(
  of: find.byType(StartupFailure),
  matching: find.byType(CircularProgressIndicator),
);

/// The Login button, spinning: signing in, or preparing the user's data.
final _busyLogin = find.descendant(
  of: find.byType(LoginScreen),
  matching: find.byType(CircularProgressIndicator),
);

/// The copy of the splash a page taking over from it comes in under.
final _splashCopy = find.descendant(
  of: find.byType(StartupReveal),
  matching: find.byType(StartupScaffold),
);

double _splashCopyOpacity(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find
          .ancestor(of: _splashCopy, matching: find.byType(FadeTransition))
          .first,
    )
    .opacity
    .value;

/// Opacity of every fade around the [page] on screen.
List<double> _fadesAbove(WidgetTester tester, Type page) => [
  for (final fade in tester.widgetList<FadeTransition>(
    find.ancestor(of: find.byType(page), matching: find.byType(FadeTransition)),
  ))
    fade.opacity.value,
];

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
/// [MaterialApp.router] driven by [routerProvider].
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
        unseenRejectedAttendancesProvider.overrideWithValue(const []),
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

/// Taps Home's Leave entry and reports whether it opened the Leave page.
Future<bool> _openLeave(WidgetTester tester) async {
  expect(_leaveMenu, findsOneWidget);
  await tester.ensureVisible(_leaveMenu);
  await tester.pump();
  await tester.tap(_leaveMenu, warnIfMissed: false);
  await _advance(tester);
  // Home pushes the page (the router's base location stays Home).
  return find.byType(LeaveLandingScreen).evaluate().isNotEmpty;
}

/// Reports the session in use as rejected, as the auth interceptor does after
/// a `401` for the stored token.
void _revoke(_App app) =>
    app.container.read(sessionRevocationProvider.notifier).revoked();

/// A backend whose dashboard answers `401`: the interceptor reports the
/// rejected session through [onRevoked].
class _RejectingAttendanceRepository extends FakeAttendanceRepository {
  void Function()? onRevoked;

  @override
  Future<ApiResult<AttendanceDashboardModel>> dashboard({String? month}) async {
    dashboardCalls++;
    onRevoked?.call();
    return Failure(const UnauthorizedException());
  }
}

/// Signs in as [user] on the Login page, as LoginNotifier does after a
/// successful POST /auth/login.
Future<void> _signIn(_App app, WidgetTester tester, UserModel user) async {
  app.container.read(authProvider.notifier).onAuthenticated(user);
  await tester.pump();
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
      expect(_busyLogin, findsNothing);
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
      await _advance(tester);

      expect(app.location, RoutePaths.home);
      expect(find.byType(SplashPage), findsNothing);
      expect(attendance.dashboardCalls, 0);
    });
  });

  group('Prepared data (the usual start)', () {
    testWidgets('a valid session goes from the splash straight to Home', (
      tester,
    ) async {
      final attendance = FakeAttendanceRepository();
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(token: 'valid-token'),
        attendance: attendance,
        caches: warmStartupCaches(),
      );

      // Frame by frame through the whole start: the logo alone, then Home.
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(_splashProgress, findsNothing, reason: 'at ${i * 50}ms');
        expect(find.byType(StartupFailure), findsNothing);
      }
      expect(app.location, RoutePaths.home);
      expect(app.visited.toSet(), {RoutePaths.splash, RoutePaths.home});
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(attendance.dashboardCalls, 0);
      expect(attendance.locationsCalls, 0);
      // And Home answers straight away.
      expect(await _openLeave(tester), isTrue);
    });

    testWidgets('offline, the cached user and data restore straight to Home', (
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
      expect(auth.loggedOut, isFalse);
      expect(attendance.dashboardCalls, 0);
      expect(attendance.locationsCalls, 0);
    });
  });

  group('Offline bootstrap, before Home', () {
    testWidgets('a fresh login keeps Login busy until the data is ready', (
      tester,
    ) async {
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

      await _signIn(app, tester, startupUser);
      // Well past any delay: still Login, with its button spinning, and no
      // other page in between.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(app.location, RoutePaths.login, reason: 'at ${i * 100}ms');
        expect(_busyLogin, findsOneWidget, reason: 'at ${i * 100}ms');
      }
      expect(find.byType(HomeScreen), findsNothing);
      expect(app.visited.toSet(), {RoutePaths.splash, RoutePaths.login});
      // Both halves are fetched at once.
      expect(attendance.dashboardCalls, 1);
      expect(attendance.locationsCalls, 1);

      attendance.gate!.complete();
      await _advance(tester);

      expect(app.location, RoutePaths.home);
      expect(caches.dashboard.byUser[startupUser.id], startupDashboard);
      expect(caches.offices.initialized, isTrue);
      expect(await _openLeave(tester), isTrue);
    });

    testWidgets('a cold start without prepared data keeps the splash up', (
      tester,
    ) async {
      final attendance = FakeAttendanceRepository()..gate = Completer();
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(token: 'valid-token'),
        attendance: attendance,
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(app.location, RoutePaths.splash, reason: 'at ${i * 100}ms');
        expect(_splashProgress, findsNothing, reason: 'at ${i * 100}ms');
      }
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(StartupFailure), findsNothing);

      attendance.gate!.complete();
      await _advance(tester);
      expect(app.location, RoutePaths.home);
      expect(app.visited.toSet(), {RoutePaths.splash, RoutePaths.home});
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
      expect(app.location, RoutePaths.splash);
      expect(find.byType(LeaveLandingScreen), findsNothing);

      attendance.gate!.complete();
      await _advance(tester);
      app.container.read(routerProvider).go(RoutePaths.leave);
      await _advance(tester);
      expect(app.location, RoutePaths.leave);
    });

    testWidgets('offline without prepared data, the splash explains it', (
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

      expect(app.location, RoutePaths.splash);
      expect(find.text(_bootstrapFailed), findsOneWidget);
      expect(find.text(_retry), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
    });

    testWidgets('a fresh login that cannot prepare the data ends on the '
        'splash, explained', (tester) async {
      final attendance = FakeAttendanceRepository()
        ..dashboardResult = Failure(const NetworkException());
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(),
        attendance: attendance,
      );
      await _advance(tester);

      await _signIn(app, tester, startupUser);
      await _advance(tester);

      expect(app.location, RoutePaths.splash);
      expect(find.text(_bootstrapFailed), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
    });

    testWidgets('switching accounts waits for the new user\'s data', (
      tester,
    ) async {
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

      await app.container.read(authProvider.notifier).logout();
      await _advance(tester);
      expect(app.location, RoutePaths.login);

      // The first user's readiness must not carry over to the second.
      attendance.gate = Completer();
      await _signIn(app, tester, _otherUser);
      expect(
        isOfflineBootstrapReady(
          app.container.read(offlineBootstrapProvider),
          userId: _otherUser.id,
        ),
        isFalse,
      );
      await _advance(tester);
      expect(app.location, RoutePaths.login);
      expect(_busyLogin, findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);

      attendance.gate!.complete();
      await _advance(tester);
      expect(app.location, RoutePaths.home);
      expect(caches.dashboard.byUser[_otherUser.id], startupDashboard);
      expect(await _openLeave(tester), isTrue);
    });
  });

  group('Offline bootstrap retry', () {
    testWidgets('retrying keeps the failure with a busy button, then goes to '
        'Home', (tester) async {
      final attendance = FakeAttendanceRepository()
        ..dashboardResult = Failure(const NetworkException());
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(token: 'valid-token'),
        attendance: attendance,
      );
      await _advance(tester);

      expect(app.location, RoutePaths.splash);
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

      // The page stays as it is; only the button turns into a spinner.
      expect(find.text(_bootstrapFailed), findsOneWidget);
      expect(_busyRetry, findsOneWidget);
      expect(attendance.dashboardCalls, 2, reason: 'one retry, not two');
      expect(attendance.locationsCalls, 1, reason: 'offices already stored');

      attendance.gate!.complete();
      await _advance(tester);

      expect(app.location, RoutePaths.home);
      expect(await _openLeave(tester), isTrue);
    });

    testWidgets('automatic retries never flash a failure', (tester) async {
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
      await _signIn(app, tester, startupUser);
      await tester.pump();

      // First attempt failed; retries 1 (300ms) and 2 (600ms) are pending:
      // still Login, still busy, nothing failed on screen.
      expect(attendance.dashboardCalls, 1);
      expect(app.location, RoutePaths.login);
      expect(_busyLogin, findsOneWidget);
      expect(find.text(_bootstrapFailed), findsNothing);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(attendance.dashboardCalls, 2);
      expect(app.location, RoutePaths.login);
      expect(find.text(_bootstrapFailed), findsNothing);

      await tester.pump(const Duration(milliseconds: 600));
      await _advance(tester);

      // Retries exhausted: a stable, actionable failure on the splash.
      expect(attendance.dashboardCalls, 3);
      expect(app.location, RoutePaths.splash);
      expect(find.text(_bootstrapFailed), findsOneWidget);
      expect(find.text(_retry), findsOneWidget);
      expect(_busyRetry, findsNothing);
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
        expect(_busyRetry, findsNothing);

        // Retry: the failure stays, its button busy, while the session
        // resolves; then the app.
        auth.tokenGate = Completer();
        await tester.tap(find.text(_retry));
        await tester.pump();
        await tester.pump();

        expect(find.text(_sessionFailed), findsOneWidget);
        expect(_busyRetry, findsOneWidget);

        auth.tokenGate!.complete();
        await _advance(tester);

        expect(auth.tokenReads, 2);
        expect(app.location, RoutePaths.home);
        expect(find.byType(HomeScreen), findsOneWidget);
      },
    );

    testWidgets(
      'automatic retries keep the plain splash, then offer recovery',
      (tester) async {
        final auth = FakeAuthRepository(token: 'valid-token', tokenFailures: 3);
        final app = await _pumpApp(tester, auth: auth, retry: appRetryPolicy);
        await tester.pump();
        await tester.pump();

        expect(auth.tokenReads, 1);
        expect(find.text(_sessionFailed), findsNothing);
        expect(_splashProgress, findsNothing);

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
      },
    );
  });

  group('A session the server ends while the app is in use', () {
    testWidgets('Home goes to Login once, which says why once', (tester) async {
      final auth = FakeAuthRepository(token: 'valid-token');
      final app = await _pumpApp(
        tester,
        auth: auth,
        caches: warmStartupCaches(),
      );
      await _advance(tester);
      expect(app.location, RoutePaths.home);

      // Several requests rejected at once.
      _revoke(app);
      _revoke(app);
      await tester.pump();
      _revoke(app);
      await _advance(tester);

      expect(app.location, RoutePaths.login);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        app.visited.where((path) => path == RoutePaths.login),
        hasLength(1),
      );
      expect(find.text(_sessionExpired), findsOneWidget);
      expect(
        find.widgetWithIcon(SnackBar, Icons.warning_amber_rounded),
        findsOneWidget,
      );
      // The token was already gone: no logout request.
      expect(auth.loggedOut, isFalse);

      // Shown once: gone after its time, and not again while Login stays.
      await tester.pump(const Duration(seconds: 5));
      await _advance(tester);
      expect(find.text(_sessionExpired), findsNothing);
      _revoke(app);
      await _advance(tester);
      expect(find.text(_sessionExpired), findsNothing);
      expect(app.location, RoutePaths.login);
    });

    testWidgets('signing in again opens Home without the notice', (
      tester,
    ) async {
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(token: 'valid-token'),
        caches: warmStartupCaches(),
      );
      await _advance(tester);
      _revoke(app);
      await _advance(tester);
      await tester.pump(const Duration(seconds: 5));
      await _advance(tester);

      await _signIn(app, tester, startupUser);
      await _advance(tester);

      expect(app.location, RoutePaths.home);
      expect(find.text(_sessionExpired), findsNothing);
    });

    testWidgets('a session rejected while its data is prepared goes to Login, '
        'not a stuck splash', (tester) async {
      // Offline-looking start (the profile check timed out), so the session
      // is restored from the cache; then the server rejects the token while
      // the offline data is fetched.
      final attendance = _RejectingAttendanceRepository();
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(
          token: 'revoked-token',
          meResult: Failure(const RequestTimeoutException()),
          cached: startupUser,
        ),
        attendance: attendance,
        retry: appRetryPolicy,
      );
      attendance.onRevoked = () => _revoke(app);
      await _advance(tester, frames: 20);

      expect(attendance.dashboardCalls, greaterThan(0));
      expect(app.location, RoutePaths.login);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(StartupFailure), findsNothing);
      expect(find.text(_sessionExpired), findsOneWidget);
      // Nothing busy left on Login: the form is ready to sign in again.
      expect(_busyLogin, findsNothing);
    });

    testWidgets('a manual logout from Home goes to Login without the notice', (
      tester,
    ) async {
      final auth = FakeAuthRepository(token: 'valid-token');
      final app = await _pumpApp(
        tester,
        auth: auth,
        caches: warmStartupCaches(),
      );
      await _advance(tester);

      await tester.tap(find.byTooltip('Keluar'));
      await _advance(tester);

      expect(app.location, RoutePaths.login);
      expect(auth.loggedOut, isTrue);
      expect(find.text(_sessionExpired), findsNothing);
    });

    testWidgets('a cold start with a rejected token signs out quietly, as '
        'before', (tester) async {
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(
          token: 'expired-token',
          meResult: Failure(const UnauthorizedException()),
          cached: startupUser,
        ),
      );
      await _advance(tester);

      expect(app.location, RoutePaths.login);
      expect(find.text(_sessionExpired), findsNothing);
    });
  });

  group('Startup transitions', () {
    testWidgets('the splash dissolves away over Login, without a slide', (
      tester,
    ) async {
      final app = await _pumpApp(tester, auth: FakeAuthRepository());
      // No stored token: the session resolves and Login takes over.
      await tester.pump();
      await tester.pump();
      expect(app.location, RoutePaths.login);
      await tester.pump();

      // Login is in place at once, whole, under a copy of the splash, so the
      // switch itself shows nothing.
      expect(find.byType(SplashPage), findsNothing);
      expect(tester.getTopLeft(find.byType(LoginScreen)), Offset.zero);
      expect(_fadesAbove(tester, LoginScreen), everyElement(1.0));
      expect(_splashCopyOpacity(tester), 1);

      // Once Login is on screen, the copy dissolves, in about a third of a
      // second, and goes.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(_splashCopyOpacity(tester), allOf(greaterThan(0), lessThan(1)));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(_splashCopy, findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('the splash dissolves into a complete Home', (tester) async {
      final app = await _pumpApp(
        tester,
        auth: FakeAuthRepository(token: 'valid-token'),
        caches: warmStartupCaches(),
      );
      await tester.pump();
      await tester.pump();
      expect(app.location, RoutePaths.home);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      // Half-way through the dissolve, Home is already whole underneath: no
      // spinner on its attendance card (its data is at hand) and nothing in
      // its place.
      expect(find.byType(SplashPage), findsNothing);
      expect(_splashCopyOpacity(tester), allOf(greaterThan(0), lessThan(1)));
      expect(tester.getTopLeft(find.byType(HomeScreen)), Offset.zero);
      expect(
        find.descendant(
          of: find.byType(HomeScreen),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      expect(find.text('Absensi, 22 Juli 2026'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(_splashCopy, findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('Login hands over to Home with the quick cross-fade', (
      tester,
    ) async {
      final app = await _pumpApp(tester, auth: FakeAuthRepository());
      await _advance(tester);
      expect(app.location, RoutePaths.login);

      await _signIn(app, tester, startupUser);
      await tester.pump();
      await tester.pump();
      expect(app.location, RoutePaths.home);
      await tester.pump(const Duration(milliseconds: 100));

      // Not from the splash: Home fades in over Login, with no splash copy.
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(_splashCopy, findsNothing);
      expect(
        _fadesAbove(tester, HomeScreen).any((opacity) => opacity < 1),
        isTrue,
      );

      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump();
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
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
