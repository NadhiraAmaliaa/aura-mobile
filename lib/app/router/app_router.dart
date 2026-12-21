import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../features/attendance/presentation/screens/attendance_dashboard_screen.dart';
import '../../features/attendance/presentation/screens/attendance_history_screen.dart';
import '../../features/attendance/presentation/screens/attendance_presence_screen.dart';
import '../../features/auth/presentation/providers/auth_notifier.dart';
import '../../features/auth/presentation/providers/auth_state.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/late_arrival/data/models/late_arrival_models.dart';
import '../../features/late_arrival/presentation/screens/late_arrival_detail_screen.dart';
import '../../features/late_arrival/presentation/screens/late_arrival_screen.dart';
import '../../features/late_arrival/presentation/screens/late_arrival_submit_screen.dart';
import '../../features/leave/presentation/providers/leave_list_state.dart';
import '../../features/leave/presentation/screens/leave_detail_screen.dart';
import '../../features/leave/presentation/screens/leave_landing_screen.dart';
import '../../features/leave/presentation/screens/leave_list_screen.dart';
import '../../features/leave/presentation/screens/leave_submit_screen.dart';
import '../../features/profile/presentation/screens/change_password_screen.dart';
import '../../features/profile/presentation/screens/contact_edit_screen.dart';
import '../../features/profile/presentation/screens/internship_info_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/surat/presentation/screens/surat_submit_screen.dart';
import '../bootstrap/offline_bootstrap_provider.dart';
import '../splash_page.dart';
import '../startup_view.dart';
import 'routes.dart';

part 'app_router.g.dart';

/// The app's [GoRouter], driven by [AuthNotifier].
///
/// The redirect is pure and cheap: it only reads the current auth snapshot and
/// returns a path. Re-evaluation is triggered by a [ValueNotifier] bumped
/// whenever the auth state changes (see architecture doc §8).
@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authProvider, (_, _) => refresh.value++);
  ref.listen(offlineBootstrapProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: RoutePaths.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final location = state.matchedLocation;

      // Session still resolving on cold start -> hold on the splash. A restore
      // that failed outright (e.g. unreadable secure storage) also holds here:
      // it is neither signed in nor signed out, and the splash offers a retry.
      if (auth.isLoading || !auth.hasValue) {
        return location == RoutePaths.splash ? null : RoutePaths.splash;
      }

      final session = auth.value;
      final atLogin = location == RoutePaths.login;
      final atSplash = location == RoutePaths.splash;

      if (session is! Authenticated) {
        return atLogin ? null : RoutePaths.login;
      }

      // Authenticated, but the minimum offline dataset must be ready for this
      // user before any page past sign-in opens, so no feature screen starts
      // working before its offline data exists. The wait stays on the page
      // already showing, with no loading page of its own: a cold start keeps
      // the splash up (usually an instant cache hit), and a fresh sign-in
      // keeps Login, its button still busy. A failure, once automatic retries
      // are exhausted, is explained on the splash with a retry.
      final bootstrap = ref.read(offlineBootstrapProvider);
      if (!isOfflineBootstrapReady(bootstrap, userId: session.user.id)) {
        final failed = bootstrap.hasError && !bootstrap.isLoading;
        if (atLogin && !failed) return null;
        return atSplash ? null : RoutePaths.splash;
      }

      // Ready. Authenticated users have no business on splash/login.
      if (atLogin || atSplash) return RoutePaths.home;
      return null;
    },
    routes: [
      // The startup hand-offs (splash, login, Home) cross-fade; see
      // _StartupPage.
      GoRoute(
        path: RoutePaths.splash,
        name: RouteNames.splash,
        pageBuilder: (context, state) => _StartupPage(
          key: state.pageKey,
          name: state.name,
          child: const SplashPage(),
        ),
      ),
      GoRoute(
        path: RoutePaths.login,
        name: RouteNames.login,
        pageBuilder: (context, state) => _StartupPage(
          key: state.pageKey,
          name: state.name,
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.home,
        name: RouteNames.home,
        pageBuilder: (context, state) => _StartupPage(
          key: state.pageKey,
          name: state.name,
          child: const HomeScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.attendance,
        name: RouteNames.attendance,
        builder: (context, state) => const AttendanceDashboardScreen(),
        routes: [
          GoRoute(
            path: RoutePaths.attendanceHistory,
            name: RouteNames.attendanceHistory,
            builder: (context, state) => const AttendanceHistoryScreen(),
          ),
          GoRoute(
            path: RoutePaths.attendancePresence,
            name: RouteNames.attendancePresence,
            builder: (context, state) => const AttendancePresenceScreen(),
          ),
        ],
      ),
      GoRoute(
        path: RoutePaths.leave,
        name: RouteNames.leave,
        builder: (context, state) => const LeaveLandingScreen(),
        routes: [
          GoRoute(
            path: RoutePaths.leaveSubmit,
            name: RouteNames.leaveSubmit,
            builder: (context, state) => const LeaveSubmitScreen(),
          ),
          GoRoute(
            path: RoutePaths.leavePending,
            name: RouteNames.leavePending,
            builder: (context, state) =>
                const LeaveListScreen(filter: LeaveListFilter.pending),
          ),
          GoRoute(
            path: RoutePaths.leaveHistory,
            name: RouteNames.leaveHistory,
            builder: (context, state) =>
                const LeaveListScreen(filter: LeaveListFilter.history),
          ),
          GoRoute(
            path: RoutePaths.leaveDetail,
            name: RouteNames.leaveDetail,
            builder: (context, state) =>
                LeaveDetailScreen(id: int.parse(state.pathParameters['id']!)),
          ),
          GoRoute(
            path: RoutePaths.leaveSurat,
            name: RouteNames.leaveSurat,
            builder: (context, state) => const SuratSubmitScreen(),
          ),
          GoRoute(
            path: RoutePaths.leaveLateArrival,
            name: RouteNames.leaveLateArrival,
            builder: (context, state) => const LateArrivalScreen(),
            routes: [
              GoRoute(
                path: RoutePaths.leaveLateArrivalSubmit,
                name: RouteNames.leaveLateArrivalSubmit,
                builder: (context, state) => const LateArrivalSubmitScreen(),
              ),
              GoRoute(
                path: RoutePaths.leaveLateArrivalDetail,
                name: RouteNames.leaveLateArrivalDetail,
                builder: (context, state) => LateArrivalDetailScreen(
                  notice: switch (state.extra) {
                    final LateArrivalNoticeModel notice => notice,
                    _ => null,
                  },
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RoutePaths.profile,
        name: RouteNames.profile,
        builder: (context, state) => const ProfileScreen(),
        routes: [
          GoRoute(
            path: RoutePaths.profileInternship,
            name: RouteNames.profileInternship,
            builder: (context, state) => const InternshipInfoScreen(),
          ),
          GoRoute(
            path: RoutePaths.profileContact,
            name: RouteNames.profileContact,
            builder: (context, state) => const ContactEditScreen(),
          ),
          GoRoute(
            path: RoutePaths.profilePassword,
            name: RouteNames.profilePassword,
            builder: (context, state) => const ChangePasswordScreen(),
          ),
        ],
      ),
    ],
  );
}

/// How long a startup hand-off takes: short enough not to slow startup down.
const _startupFade = Duration(milliseconds: 200);

/// The page of a startup hand-off route (splash, login, Home).
///
/// Its route takes over in place instead of with the platform push (a slide
/// on iOS, a 450ms fade-forward on Android), so leaving the splash — which
/// matches the native launch screen — reads as one continuous screen: from
/// the plain splash, the splash dissolves away over it ([StartupReveal]);
/// otherwise (Login to Home, a failure to Home) it fades in over the page it
/// replaces.
/// Everything else is a regular Material page route; in particular a page
/// later pushed on top (Home → Profile, Attendance, Leave) still moves it out
/// with the platform transition, exactly as with a [MaterialPage].
class _StartupPage extends Page<void> {
  const _StartupPage({required this.child, super.key, super.name});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _StartupPageRoute(
    this,
    overSplash: child is! SplashPage && SplashPage.showsPlainLogo,
  );
}

class _StartupPageRoute extends PageRoute<void>
    with MaterialRouteTransitionMixin<void> {
  _StartupPageRoute(_StartupPage page, {required this.overSplash})
    : super(settings: page);

  /// Whether this page takes over from the plain splash: it is then in place
  /// at once, under a copy of the splash that dissolves once the page is on
  /// screen ([StartupReveal]), instead of fading in over it. A fade starting
  /// with the page's first, costliest frame lost its opening to that frame
  /// and read as a cut on a phone.
  final bool overSplash;

  @override
  Widget buildContent(BuildContext context) {
    final child = (settings as _StartupPage).child;
    return overSplash ? StartupReveal(child: child) : child;
  }

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => overSplash ? Duration.zero : _startupFade;

  @override
  Duration get reverseTransitionDuration => _startupFade;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurveTween(curve: Curves.easeOut).animate(animation),
      // The platform transition, with its entrance already complete, still
      // handles this page being covered by one pushed on top.
      child: super.buildTransitions(
        context,
        kAlwaysCompleteAnimation,
        secondaryAnimation,
        child,
      ),
    );
  }
}
