import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../attendance/data/local/offline_providers.dart';
import '../../../attendance/data/models/attendance_models.dart';
import '../../../auth/presentation/providers/current_user_provider.dart';

part 'home_dashboard_snapshot_provider.g.dart';

/// The signed-in user's attendance dashboard as last stored on this device,
/// for Home's summary card to show at once while the live dashboard loads.
///
/// Read-only and display-only: it never fetches, never writes the cache, and
/// is only watched until `attendanceDashboardProvider` (which still loads from
/// the server first, and which every attendance rule keeps using) has
/// something to show. The snapshot is the one the offline bootstrap guarantees
/// before Home opens, kept current by every successful dashboard load and
/// every synced check-in/check-out.
///
/// Scoped to [currentUserIdProvider], like the cache itself: it re-reads when
/// the user changes, and never returns another user's snapshot. `null` when
/// signed out, when nothing is stored for this user, or when the store cannot
/// be read; Home then shows its spinner exactly as before.
@riverpod
Future<AttendanceDashboardModel?> homeDashboardSnapshot(Ref ref) async {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;
  try {
    final cache = await ref.watch(dashboardCacheStoreProvider.future);
    return await cache.read(userId);
  } on Object {
    // A display shortcut only: an unreadable store just means no shortcut.
    return null;
  }
}
