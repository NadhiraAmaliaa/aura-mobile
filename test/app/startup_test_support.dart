import 'dart:async';
import 'dart:io';

import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/features/attendance/data/local/attendance_queue_entry.dart';
import 'package:aura_mobile/features/attendance/data/local/dashboard_cache_store.dart';
import 'package:aura_mobile/features/attendance/data/local/office_config_cache_store.dart';
import 'package:aura_mobile/features/attendance/data/models/attendance_models.dart';
import 'package:aura_mobile/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:aura_mobile/features/auth/data/models/auth_models.dart';
import 'package:aura_mobile/features/auth/data/models/user_model.dart';
import 'package:aura_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:flutter/services.dart';

// Shared I/O fakes for startup tests (session restore + offline bootstrap).

const startupUser = UserModel(id: 7, name: 'Intern Satu', role: 'intern');

const startupDashboard = AttendanceDashboardModel(
  today: AttendanceTodayModel(
    date: '2026-07-22',
    isWorkingDay: true,
    workHours: WorkHoursModel(start: '08:00', end: '17:00'),
  ),
  summary: MonthlySummaryModel(month: '2026-07'),
);

const startupOffices = [
  AttendanceLocationModel(
    id: 1,
    name: 'Kantor Pusat',
    latitude: -6.2,
    longitude: 106.8,
    radius: 100,
  ),
];

/// Scriptable session storage + `/auth/me`.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.token,
    this.meResult = const Success(startupUser),
    this.cached,
    this.tokenFailures = 0,
  });

  String? token;
  ApiResult<UserModel> meResult;
  UserModel? cached;

  /// How many upcoming token reads fail like a corrupted Android keystore.
  int tokenFailures;

  /// When set, token reads wait here so the resolving window is observable.
  Completer<void>? tokenGate;

  int tokenReads = 0;
  bool loggedOut = false;

  @override
  Future<String?> currentToken() async {
    tokenReads++;
    await tokenGate?.future;
    if (tokenFailures > 0) {
      tokenFailures--;
      throw PlatformException(
        code: 'BadPaddingException',
        message: 'error:1e000065:Cipher functions:OPENSSL_internal',
      );
    }
    return token;
  }

  @override
  Future<ApiResult<UserModel>> me() async => meResult;

  @override
  Future<UserModel?> cachedUser() async => cached;

  @override
  Future<ApiResult<void>> logout() async {
    loggedOut = true;
    token = null;
    cached = null;
    return const Success<void>(null);
  }

  @override
  Future<ApiResult<UserModel>> login(LoginRequest request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<UserModel>> updateContact(ContactUpdateRequest request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<void>> updatePassword(PasswordUpdateRequest request) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<UserModel>> updateAvatar(File photo) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<UserModel>> deleteAvatar() => throw UnimplementedError();
}

/// Backend for the offline bootstrap's dashboard/offices fetches.
class FakeAttendanceRepository implements AttendanceRepository {
  ApiResult<AttendanceDashboardModel> dashboardResult = const Success(
    startupDashboard,
  );

  /// When set, `dashboard()` waits here so the in-flight bootstrap is
  /// observable.
  Completer<void>? gate;

  int dashboardCalls = 0;
  int locationsCalls = 0;

  @override
  Future<ApiResult<AttendanceDashboardModel>> dashboard({String? month}) async {
    dashboardCalls++;
    await gate?.future;
    return dashboardResult;
  }

  @override
  Future<ApiResult<List<AttendanceLocationModel>>> locations() async {
    locationsCalls++;
    return const Success(startupOffices);
  }

  @override
  Future<ApiResult<AttendanceHistoryModel>> history({
    int? page,
    int? perPage,
    String? month,
  }) => throw UnimplementedError();

  @override
  Future<ApiResult<AttendanceModel>> syncEvent(AttendanceQueueEntry entry) =>
      throw UnimplementedError();
}

class FakeDashboardCache implements DashboardCacheStore {
  final Map<int, AttendanceDashboardModel> byUser = {};

  @override
  Future<AttendanceDashboardModel?> read(int userId) async => byUser[userId];

  @override
  Future<void> save(int userId, AttendanceDashboardModel dashboard) async {
    byUser[userId] = dashboard;
  }
}

class FakeOfficeCache implements OfficeConfigCacheStore {
  List<AttendanceLocationModel> offices = const [];
  bool initialized = false;

  @override
  Future<List<AttendanceLocationModel>> all() async => offices;

  @override
  Future<bool> isInitialized() async => initialized;

  @override
  Future<void> replaceAll(List<AttendanceLocationModel> offices) async {
    this.offices = offices;
    initialized = true;
  }
}

typedef StartupCaches = ({
  FakeDashboardCache dashboard,
  FakeOfficeCache offices,
});

/// A user with no prior data on this device: the bootstrap must fetch.
StartupCaches emptyStartupCaches() =>
    (dashboard: FakeDashboardCache(), offices: FakeOfficeCache());

/// A user prepared on an earlier launch: the bootstrap is a no-op.
StartupCaches warmStartupCaches() => (
  dashboard: FakeDashboardCache()..byUser[startupUser.id] = startupDashboard,
  offices: FakeOfficeCache()
    ..offices = startupOffices
    ..initialized = true,
);

/// main.dart's retry policy: two automatic retries, then a stable error.
Duration? appRetryPolicy(int retryCount, Object error) =>
    retryCount >= 2 ? null : Duration(milliseconds: 300 * (retryCount + 1));
