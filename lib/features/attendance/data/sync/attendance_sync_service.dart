import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_result.dart';
import '../../domain/repositories/attendance_repository.dart';
import '../local/attendance_queue_entry.dart';
import '../local/attendance_queue_store.dart';
import '../local/dashboard_cache_store.dart';
import '../models/attendance_models.dart';

/// How a single sync attempt was resolved.
enum SyncOutcome {
  /// The backend accepted the event.
  synced,

  /// The backend terminally rejected the event (e.g. outside the office
  /// radius, stale capture). Retrying would not help.
  rejected,

  /// A transient failure (offline, timeout, 5xx, auth). The event stays
  /// pending and will be retried on the next flush.
  retryLater,
}

/// Aggregate result of flushing the queue.
class SyncSummary {
  const SyncSummary({
    required this.synced,
    required this.rejected,
    required this.stillPending,
  });

  final int synced;
  final int rejected;
  final int stillPending;
}

/// Drives the "always enqueue, then sync" flow.
///
/// Every captured action is persisted first ([enqueue]) so it survives an app
/// kill or network outage, then an immediate sync is attempted. [flush] retries
/// everything still pending, oldest first, and stops early on the first
/// transient failure to avoid hammering an unreachable network.
///
/// After every successful sync the record the backend returns is folded into
/// the owner's cached dashboard for that day, so a failed follow-up dashboard
/// refresh falls back to the server's post-sync state, not the pre-sync one.
class AttendanceSyncService {
  AttendanceSyncService(
    this._store,
    this._repository, {
    this.clock = DateTime.now,
    this._dashboardCache,
  });

  final AttendanceQueueStore _store;
  final AttendanceRepository _repository;

  /// The cached dashboards updated with each successful sync's server record.
  /// `null` skips that step.
  final DashboardCacheStore? _dashboardCache;

  /// Injectable clock, so tests can assert deterministic `syncedAt` values.
  final DateTime Function() clock;

  /// Persists [entry], then attempts to sync it once. Returns the entry with
  /// its resolved [AttendanceQueueEntry.status].
  ///
  /// A check-out compacts the queue first: at most one still-pending check-out
  /// per owner and attendance date is kept, so repeated offline taps replace the
  /// previous pending capture with the newest one instead of stacking rows.
  ///
  /// Captures are sent in the order they were made: while an older capture of
  /// the same owner is still pending, [entry] is not sent ahead of it but as
  /// part of a [flush] (oldest first, stopping at the first transient failure).
  /// The server needs the day's check-in before its check-out, so a check-out
  /// sent first would be rejected for good.
  Future<AttendanceQueueEntry> enqueue(AttendanceQueueEntry entry) async {
    if (entry.type == AttendanceEventType.checkOut) {
      await _store.replacePendingCheckOut(entry);
    } else {
      await _store.save(entry);
    }

    final owner = entry.userId;
    if (owner == null || !await _hasOlderPending(owner, entry)) {
      return _attempt(entry);
    }
    await flush(owner);
    final stored = await _store.allEntries(owner);
    // Superseded meanwhile (a newer same-day check-out replaced it): still
    // waiting, through the capture that replaced it.
    return stored
            .where((e) => e.clientEventId == entry.clientEventId)
            .firstOrNull ??
        entry;
  }

  /// Whether a capture of [owner] other than [entry] is still pending.
  Future<bool> _hasOlderPending(int owner, AttendanceQueueEntry entry) async {
    final pending = await _store.pendingEntries(owner);
    return pending.any((e) => e.clientEventId != entry.clientEventId);
  }

  /// Attempts to sync every pending entry owned by [userId], oldest first,
  /// stopping at the first transient failure.
  Future<SyncSummary> flush(int userId) async {
    final pending = await _store.pendingEntries(userId);
    var synced = 0;
    var rejected = 0;

    for (var i = 0; i < pending.length; i++) {
      final updated = await _attempt(pending[i]);
      switch (updated.status) {
        case QueuedEventStatus.synced:
          synced++;
        case QueuedEventStatus.rejected:
          rejected++;
        case QueuedEventStatus.pending:
          // Transient failure — stop; the rest are almost certainly blocked too.
          return SyncSummary(
            synced: synced,
            rejected: rejected,
            stillPending: pending.length - synced - rejected,
          );
      }
    }

    return SyncSummary(
      synced: synced,
      rejected: rejected,
      stillPending: pending.length - synced - rejected,
    );
  }

  Future<AttendanceQueueEntry> _attempt(AttendanceQueueEntry entry) async {
    final result = await _repository.syncEvent(entry);
    final attempts = entry.attempts + 1;

    final AttendanceQueueEntry updated = switch (result) {
      Success() => entry.copyWith(
        status: QueuedEventStatus.synced,
        syncedAt: clock(),
        attempts: attempts,
        lastError: null,
      ),
      Failure(:final exception) => switch (_classify(exception)) {
        SyncOutcome.rejected => entry.copyWith(
          status: QueuedEventStatus.rejected,
          attempts: attempts,
          lastError: exception.message,
        ),
        _ => entry.copyWith(attempts: attempts, lastError: exception.message),
      },
    };

    // Persist the outcome with an update, never an insert: if a concurrent
    // check-out compaction ([AttendanceQueueStore.replacePendingCheckOut]) has
    // already superseded and removed this entry, this is a no-op instead of
    // resurrecting the row. Two near-simultaneous same-day offline check-outs
    // therefore can never leave more than one pending capture.
    await _store.updateIfPresent(updated);
    if (result case Success(:final data)) {
      await _rememberSyncedRecord(entry.userId, data);
    }
    return updated;
  }

  /// Best-effort: replaces `today.attendance` in [userId]'s cached dashboard
  /// with the [record] the backend returned, when that snapshot is for the
  /// record's attendance date.
  ///
  /// The record is the server's full, current row (also for an idempotent
  /// replay or a last-write-wins no-op), so the cache never moves backwards.
  /// Never creates a snapshot, never touches its other fields, and never
  /// affects the queue outcome, which is already persisted.
  Future<void> _rememberSyncedRecord(
    int? userId,
    AttendanceModel record,
  ) async {
    final cache = _dashboardCache;
    final date = record.attendanceDate;
    if (cache == null || userId == null || date == null) return;
    try {
      final cached = await cache.read(userId);
      if (cached == null || cached.today.date != date) return;
      await cache.save(
        userId,
        cached.copyWith(today: cached.today.copyWith(attendance: record)),
      );
    } on Object {
      // Ignore: the next successful dashboard load is the source of truth.
    }
  }

  SyncOutcome _classify(AppException exception) => switch (exception) {
    ValidationException() => SyncOutcome.rejected,
    ServerException(:final statusCode)
        when _isTerminalClientError(statusCode) =>
      SyncOutcome.rejected,
    _ => SyncOutcome.retryLater,
  };

  /// A 4xx (other than auth/rate-limit) means the request itself is invalid —
  /// retrying the same payload will keep failing, so treat it as terminal.
  bool _isTerminalClientError(int? status) =>
      status != null &&
      status >= 400 &&
      status < 500 &&
      status != 401 &&
      status != 429;
}
