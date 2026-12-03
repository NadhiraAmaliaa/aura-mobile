import 'dart:async';

import 'package:aura_mobile/app/router/app_router.dart';
import 'package:aura_mobile/app/router/routes.dart';
import 'package:aura_mobile/core/messaging/messaging_providers.dart';
import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/features/attendance/data/attendance_providers.dart';
import 'package:aura_mobile/features/attendance/data/local/offline_providers.dart';
import 'package:aura_mobile/features/auth/data/auth_providers.dart';
import 'package:aura_mobile/features/leave/data/leave_providers.dart';
import 'package:aura_mobile/features/leave/data/models/leave_models.dart';
import 'package:aura_mobile/features/leave/data/models/leave_submission.dart';
import 'package:aura_mobile/features/leave/data/repositories/leave_repository.dart';
import 'package:aura_mobile/features/notifications/presentation/providers/notification_deep_link_handler.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../app/startup_test_support.dart';

class _MockMessaging extends Mock implements FirebaseMessaging {}

class _MockRouter extends Mock implements GoRouter {}

const _leave = LeaveRequestModel(
  id: 42,
  requestNumber: 'IZN-2026-0042',
  type: 'izin',
  typeLabel: 'Izin',
  reason: 'Keperluan keluarga',
  status: 'approved',
  statusLabel: 'Disetujui',
);

/// Resolves the tapped leave request so the link targets its detail page.
class _FakeLeaveRepository implements LeaveRepository {
  @override
  Future<ApiResult<LeaveRequestModel>> detail(int id) async =>
      const Success(_leave);

  @override
  Future<ApiResult<LeaveListModel>> list({
    String? filter,
    int? page,
    int? perPage,
  }) => throw UnimplementedError();

  @override
  Future<ApiResult<LeaveRequestModel>> submit(LeaveSubmission submission) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<void>> printApprovedPdf(LeaveRequestModel request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<void>> openEvidence(LeaveRequestModel request) =>
      throw UnimplementedError();
}

/// A cold start launched by tapping a leave-decision notification.
({ProviderContainer container, _MockRouter router}) _launchFromNotification({
  required FakeAttendanceRepository attendance,
  required StartupCaches caches,
}) {
  final messaging = _MockMessaging();
  when(messaging.getInitialMessage).thenAnswer(
    (_) async => const RemoteMessage(
      data: {'type': 'leave_request_decision', 'leave_request_id': '42'},
    ),
  );
  final router = _MockRouter();
  final container = ProviderContainer.test(
    retry: (_, _) => null,
    overrides: [
      authRepositoryProvider.overrideWithValue(
        FakeAuthRepository(token: 'valid-token'),
      ),
      attendanceRepositoryProvider.overrideWithValue(attendance),
      dashboardCacheStoreProvider.overrideWith((ref) async => caches.dashboard),
      officeConfigCacheStoreProvider.overrideWith(
        (ref) async => caches.offices,
      ),
      firebaseMessagingProvider.overrideWithValue(messaging),
      leaveRepositoryProvider.overrideWithValue(_FakeLeaveRepository()),
      routerProvider.overrideWithValue(router),
    ],
  );
  // Armed for the app lifetime, as AuraApp does.
  container.listen(notificationDeepLinkHandlerProvider, (_, _) {});
  return (container: container, router: router);
}

void main() {
  setUpAll(() => registerFallbackValue(<String, String>{}));

  void verifyNoNavigation(_MockRouter router) => verifyNever(
    () => router.goNamed(any(), pathParameters: any(named: 'pathParameters')),
  );

  test(
    'holds a launch notification until the bootstrap completes for the user',
    () async {
      final attendance = FakeAttendanceRepository()..gate = Completer();
      final launch = _launchFromNotification(
        attendance: attendance,
        caches: emptyStartupCaches(),
      );
      await pumpEventQueue();

      // Session restored, bootstrap still fetching: navigating now would be
      // undone by the router's redirect and the intent lost.
      expect(attendance.dashboardCalls, 1);
      verifyNoNavigation(launch.router);

      attendance.gate!.complete();
      await pumpEventQueue();

      verify(
        () => launch.router.goNamed(
          RouteNames.leaveDetail,
          pathParameters: {'id': '42'},
        ),
      ).called(1);
    },
  );

  test(
    'navigates right after restore when the data is already prepared',
    () async {
      final attendance = FakeAttendanceRepository();
      final launch = _launchFromNotification(
        attendance: attendance,
        caches: warmStartupCaches(),
      );
      await pumpEventQueue();

      expect(attendance.dashboardCalls, 0);
      verify(
        () => launch.router.goNamed(
          RouteNames.leaveDetail,
          pathParameters: {'id': '42'},
        ),
      ).called(1);
    },
  );
}
