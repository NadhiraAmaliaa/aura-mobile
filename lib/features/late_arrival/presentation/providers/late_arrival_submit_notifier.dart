import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/device/trusted_time_providers.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_result.dart';
import '../../../../core/network/offline_submission.dart';
import '../../../../shared/utils/captured_at.dart';
import '../../../attendance/data/attendance_providers.dart';
import '../../../attendance/data/local/attendance_queue_entry.dart';
import '../../../attendance/data/local/offline_providers.dart';
import '../../../attendance/data/models/attendance_models.dart';
import '../../../attendance/presentation/attendance_day.dart';
import '../../../attendance/presentation/providers/attendance_dashboard_notifier.dart';
import '../../../attendance/presentation/providers/attendance_queue_controller.dart';
import '../../../auth/presentation/providers/current_user_provider.dart';
import '../../data/late_arrival_cache_rules.dart';
import '../../data/late_arrival_providers.dart';
import '../../data/models/late_arrival_models.dart';
import '../../data/models/late_arrival_submission.dart';
import 'late_arrival_list_notifier.dart';

part 'late_arrival_submit_notifier.g.dart';

/// Shown when today's attendance is still queued on the device.
const lateArrivalPendingAttendanceMessage =
    'Masih ada absensi hari ini yang belum terkirim. Kirim absensi terlebih '
    'dahulu sebelum mengajukan Izin Datang Terlambat.';

/// Shown when today's notice already exists (mirrors the backend 409).
const lateArrivalAlreadySubmittedMessage =
    'Anda sudah mengajukan Izin Datang Terlambat hari ini.';

/// Shown when today's check-in already exists (mirrors the backend 409).
const lateArrivalAlreadyCheckedInMessage =
    'Anda sudah melakukan Check In hari ini, sehingga tidak dapat mengajukan '
    'Izin Datang Terlambat.';

/// Shown against a backend that has no IDT endpoint yet (HTTP 404).
const lateArrivalUnavailableMessage =
    'Fitur Izin Datang Terlambat belum tersedia di server.';

/// Shown when the connection dropped and the server could not be reached to
/// confirm the outcome. A provisional notice then keeps the check-in lock.
const lateArrivalUnconfirmedMessage =
    'Koneksi terputus sebelum pengajuan terkonfirmasi. Untuk sementara Check '
    'In dan Check Out dikunci sampai lewat jam masuk. Buka kembali saat '
    'online untuk memperbarui status, atau kirim ulang pengajuan.';

/// Shown when the server is reachable but holds no notice after a failed send.
const lateArrivalNotStoredMessage =
    'Pengajuan belum tersimpan di server. Silakan coba lagi.';

/// Shown when the backend throttles submissions (HTTP 429).
const lateArrivalTooManyAttemptsMessage =
    'Terlalu banyak percobaan. Silakan coba lagi dalam satu menit.';

/// Drives an Izin Datang Terlambat (IDT) submission.
///
/// Submission is online only (no queue). Before sending, today's still-queued
/// attendance is flushed: a valid check-in captured offline before the notice
/// must reach the server first, and while it cannot, the notice is refused
/// (the backend would also keep such a capture valid, see decision B4).
/// Today's cached snapshot then short-circuits a notice that already exists or
/// a check-in that is already recorded.
///
/// After a successful submission the notice is written into the owner's
/// cached dashboard right away, so the offline check-in lock holds across app
/// restarts even if no screen refreshes. A timeout / connection loss / 5xx
/// never resubmits blindly: the dashboard is asked whether the notice was
/// stored, and a stored notice counts as success. When the server cannot be
/// reached at all, the notice may already be stored, so a provisional
/// (unconfirmed) notice is cached: it keeps the offline check-in lock from
/// the moment the notice was sent, until an online dashboard load confirms or
/// clears it. The backend allows one notice per day (409), so retries can
/// never create a duplicate.
///
/// Kept alive because the form only calls [submit] via `ref.read`; an
/// auto-dispose provider would be torn down during the awaited request.
@Riverpod(keepAlive: true)
class LateArrivalSubmitNotifier extends _$LateArrivalSubmitNotifier {
  Future<ApiResult<LateArrivalNoticeModel>>? _inFlight;

  @override
  Future<void> build() async {}

  /// Submits [submission]. A second call while one is running returns the
  /// same pending result instead of sending again.
  Future<ApiResult<LateArrivalNoticeModel>> submit(
    LateArrivalSubmission submission,
  ) {
    final running = _inFlight;
    if (running != null) return running;

    final future = _submitAndTrack(submission);
    _inFlight = future;
    return future.whenComplete(() => _inFlight = null);
  }

  Future<ApiResult<LateArrivalNoticeModel>> _submitAndTrack(
    LateArrivalSubmission submission,
  ) async {
    state = const AsyncLoading();
    final result = await _submit(submission);
    if (ref.mounted) {
      state = result.fold(
        onSuccess: (_) => const AsyncData(null),
        onFailure: (error) => AsyncError(error, StackTrace.current),
      );
    }
    return result;
  }

  Future<ApiResult<LateArrivalNoticeModel>> _submit(
    LateArrivalSubmission submission,
  ) async {
    final offline = await offlineSubmissionGuard<LateArrivalNoticeModel>(ref);
    if (offline != null) return offline;

    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return const Failure(UnauthorizedException());

    final todayKey = attendanceDateKey(await _now());

    if (!await _settleTodaysQueue(userId, todayKey)) {
      return const Failure(
        ServerException(
          message: lateArrivalPendingAttendanceMessage,
          statusCode: 409,
        ),
      );
    }

    final known = await _cachedToday(userId, todayKey);
    // A provisional (unconfirmed) notice does not block: sending again is
    // safe, the backend keeps one notice per day.
    if (isConfirmedLateArrivalNotice(known?.lateArrivalNotice)) {
      return const Failure(
        ServerException(
          message: lateArrivalAlreadySubmittedMessage,
          statusCode: 409,
        ),
      );
    }
    if (known?.attendance?.checkInTime != null) {
      return const Failure(
        ServerException(
          message: lateArrivalAlreadyCheckedInMessage,
          statusCode: 409,
        ),
      );
    }

    // Captures before this moment predate the notice (decision B4); it bounds
    // a provisional lock if the outcome cannot be confirmed.
    final sentAt = await _now();
    final result = await ref
        .read(lateArrivalRepositoryProvider)
        .submit(submission);

    switch (result) {
      case Success(:final data):
        await _remember(userId, data);
        _refreshViews();
        return result;
      case Failure(:final exception):
        return _resolveFailure(userId, todayKey, submission, sentAt, exception);
    }
  }

  /// Maps a failed submission. Conflicts bring the device up to date; an
  /// unconfirmed outcome (timeout, connection loss, 5xx) is resolved by asking
  /// the server instead of resending.
  Future<ApiResult<LateArrivalNoticeModel>> _resolveFailure(
    int userId,
    String todayKey,
    LateArrivalSubmission submission,
    DateTime sentAt,
    AppException exception,
  ) async {
    switch (exception) {
      case ServerException(statusCode: 409):
        // Already submitted / checked in (another device, a lost response):
        // cache the server's snapshot so the lock and status are known.
        await _reconcile(userId);
        _refreshViews();
        return Failure(exception);
      case ServerException(statusCode: 404):
        return const Failure(
          ServerException(
            message: lateArrivalUnavailableMessage,
            statusCode: 404,
          ),
        );
      case ServerException(statusCode: 429):
        return const Failure(
          ServerException(
            message: lateArrivalTooManyAttemptsMessage,
            statusCode: 429,
          ),
        );
      case RequestTimeoutException() || NetworkException():
        return _resolveUnconfirmed(
          userId,
          todayKey,
          submission,
          sentAt,
          otherwise: NetworkException(
            message: lateArrivalNotStoredMessage,
            cause: exception,
          ),
        );
      case ServerException(:final statusCode)
          when statusCode != null && statusCode >= 500:
        return _resolveUnconfirmed(
          userId,
          todayKey,
          submission,
          sentAt,
          otherwise: exception,
        );
      default:
        return Failure(exception);
    }
  }

  /// Resolves a submission whose outcome is unknown: the request may have been
  /// stored before the connection dropped. A stored notice counts as success;
  /// a reachable server without it returns [otherwise]. When the server cannot
  /// be reached at all, a provisional notice is cached for today so the
  /// check-in lock holds offline, until an online dashboard load confirms or
  /// clears it.
  Future<ApiResult<LateArrivalNoticeModel>> _resolveUnconfirmed(
    int userId,
    String todayKey,
    LateArrivalSubmission submission,
    DateTime sentAt, {
    required AppException otherwise,
  }) async {
    final server = await _reconcile(userId);
    if (server.reachable) {
      _refreshViews();
      final today = server.today;
      final notice = today != null && today.date == todayKey
          ? today.lateArrivalNotice
          : null;
      if (notice != null && isConfirmedLateArrivalNotice(notice)) {
        return Success(notice);
      }
      return Failure(otherwise);
    }

    await _rememberUnconfirmed(userId, todayKey, submission, sentAt);
    _refreshViews();
    return const Failure(
      NetworkException(message: lateArrivalUnconfirmedMessage),
    );
  }

  /// Sends today's still-queued captures first. Returns whether none of
  /// today's captures is still pending afterwards. Older days' entries never
  /// block a notice for today.
  Future<bool> _settleTodaysQueue(int userId, String todayKey) async {
    try {
      final store = await ref.read(attendanceQueueStoreProvider.future);
      bool pendingToday(List<AttendanceQueueEntry> entries) => entries.any(
        (entry) =>
            entry.status == QueuedEventStatus.pending &&
            _capturedDateKey(entry) == todayKey,
      );

      if (!pendingToday(await store.pendingEntries(userId))) return true;

      await ref.read(attendanceQueueControllerProvider.notifier).flush();
      return !pendingToday(await store.pendingEntries(userId));
    } on Object {
      // The queue could not be read or flushed: never risk a notice that
      // would race a valid queued check-in.
      return false;
    }
  }

  /// The attendance date of a queued capture (its own `captured_at`, falling
  /// back to when it was queued).
  String _capturedDateKey(AttendanceQueueEntry entry) =>
      attendanceDateKey(DateTime.tryParse(entry.capturedAt) ?? entry.createdAt);

  /// Today's cached snapshot, or `null` when the cache is empty, unreadable or
  /// for another day.
  Future<AttendanceTodayModel?> _cachedToday(
    int userId,
    String todayKey,
  ) async {
    try {
      final cache = await ref.read(dashboardCacheStoreProvider.future);
      final today = (await cache.read(userId))?.today;
      return today != null && today.date == todayKey ? today : null;
    } on Object {
      return null;
    }
  }

  /// Writes the accepted [notice] into the owner's cached snapshot of that
  /// day (so the lock survives restarts offline), or caches a fresh snapshot
  /// when the cached one is for another day. Best effort.
  Future<void> _remember(int userId, LateArrivalNoticeModel notice) async {
    try {
      final cache = await ref.read(dashboardCacheStoreProvider.future);
      final cached = await cache.read(userId);
      if (cached != null && cached.today.date == notice.date) {
        await cache.save(
          userId,
          cached.copyWith(
            today: cached.today.copyWith(lateArrivalNotice: notice),
          ),
        );
        return;
      }
    } on Object {
      // Fall through to a fresh snapshot.
    }
    await _reconcile(userId);
  }

  /// Writes a provisional notice for today into the owner's cached snapshot of
  /// today, locking check-in from [sentAt] (captures before it predate the
  /// notice). An existing notice is kept as is: a confirmed one is final, and
  /// an earlier provisional one bounds the lock from its own, earlier send.
  /// Best effort; without today's snapshot there is nothing to lock against.
  Future<void> _rememberUnconfirmed(
    int userId,
    String todayKey,
    LateArrivalSubmission submission,
    DateTime sentAt,
  ) async {
    try {
      final cache = await ref.read(dashboardCacheStoreProvider.future);
      final cached = await cache.read(userId);
      if (cached == null ||
          cached.today.date != todayKey ||
          cached.today.lateArrivalNotice != null) {
        return;
      }
      await cache.save(
        userId,
        cached.copyWith(
          today: cached.today.copyWith(
            lateArrivalNotice: LateArrivalNoticeModel(
              id: 0,
              date: todayKey,
              reason: submission.reason,
              hasAttachment: submission.attachment != null,
              submittedAt: formatCapturedAt(sentAt),
              unconfirmed: true,
            ),
          ),
        ),
      );
    } on Object {
      // Ignore: the server stays the authority on sync.
    }
  }

  /// Fetches the dashboard and caches it for [userId] (keeping a confirmed
  /// notice the device already knows; see [keepKnownLateArrivalNotice]).
  /// Returns whether the server answered and today's snapshot. Best effort.
  Future<({bool reachable, AttendanceTodayModel? today})> _reconcile(
    int userId,
  ) async {
    try {
      final result = await ref.read(attendanceRepositoryProvider).dashboard();
      if (result case Success(:final data)) {
        var snapshot = data;
        try {
          final cache = await ref.read(dashboardCacheStoreProvider.future);
          snapshot = keepKnownLateArrivalNotice(
            cached: await cache.read(userId),
            fresh: data,
          );
          await cache.save(userId, snapshot);
        } on Object {
          // The server answered; caching is an optimisation.
        }
        return (reachable: true, today: snapshot.today);
      }
    } on Object {
      // Treated as unreachable below.
    }
    return (reachable: false, today: null);
  }

  /// Lets the dashboard (lock source) and the IDT history reload.
  void _refreshViews() {
    if (!ref.mounted) return;
    ref.invalidate(attendanceDashboardProvider);
    ref.invalidate(lateArrivalListProvider);
  }

  /// The trusted "now" for today's date, falling back to the device clock
  /// when no trusted anchor exists (the backend decides the date anyway).
  Future<DateTime> _now() async {
    try {
      final trusted = await ref.read(trustedTimeServiceProvider.future);
      return (await trusted.now()).toLocal();
    } on Object {
      return DateTime.now();
    }
  }
}
